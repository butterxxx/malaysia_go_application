
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:nfc_manager/ndef_record.dart';
import 'nfc_success_page.dart';
import 'database/database_link.dart';


double _nfcResponsiveScale(
    BuildContext context, {
      double min = 0.82,
      double max = 1.16,
    }) {
  final double width =
      MediaQuery.sizeOf(context).width;

  return (width / 390.0)
      .clamp(min, max)
      .toDouble();
}

// =============================================================
// NFC GAME CHECKPOINT DATA
// Loaded from Supabase: public.nfc_checkpoints
// =============================================================

final List<Map<String, dynamic>> nfcGameCheckpoints = [];

bool _nfcGameCheckpointsLoading = false;

Future<void> loadNfcGameCheckpoints() async {
  if (_nfcGameCheckpointsLoading) {
    return;
  }

  _nfcGameCheckpointsLoading = true;

  try {
    final List<dynamic> response =
    await DatabaseLink.client
        .from('nfc_checkpoints')
        .select(
      'id, checkpoint_code, name, short_name, object_name, '
          'where_to_find, cultural_story, reward, latitude, longitude, '
          'image_url, badge_image_path, active, unlock_order',
    )
        .eq('active', true)
        .order(
      'unlock_order',
      ascending: true,
    );

    final List<Map<String, dynamic>> loaded =
    response.map<Map<String, dynamic>>((dynamic item) {
      final Map<String, dynamic> row =
      Map<String, dynamic>.from(item as Map);

      return <String, dynamic>{
        // Keep the old camelCase keys so the existing NFC UI,
        // popup and Explore page do not need to change yet.
        'databaseId': row['id']?.toString() ?? '',
        'checkpointId': row['checkpoint_code']?.toString() ?? '',
        'name': row['name']?.toString() ?? 'NFC Checkpoint',
        'shortName':
        row['short_name']?.toString() ??
            row['name']?.toString() ??
            'NFC',
        'objectName':
        row['object_name']?.toString() ??
            'Checkpoint Object',
        'whereToFind':
        row['where_to_find']?.toString() ??
            'Look around this heritage place.',
        'culturalStory':
        row['cultural_story']?.toString() ??
            'Explore this place to discover more about its cultural significance.',
        'reward': (row['reward'] as num?)?.toInt() ?? 10,
        'latitude': (row['latitude'] as num?)?.toDouble() ?? 0.0,
        'longitude': (row['longitude'] as num?)?.toDouble() ?? 0.0,
        'imageUrl': row['image_url']?.toString() ?? '',
        'badgeImagePath':
        row['badge_image_path']?.toString() ?? '',
        'badgeImageUrl':
        (row['badge_image_path']?.toString().trim().isNotEmpty ?? false)
            ? DatabaseLink.client.storage
            .from('Badges')
            .getPublicUrl(
          row['badge_image_path'].toString().trim(),
        )
            : '',
        'active': row['active'] == true,
        'unlockOrder': (row['unlock_order'] as num?)?.toInt() ?? 1,
      };
    }).toList();

    nfcGameCheckpoints
      ..clear()
      ..addAll(loaded);

    debugPrint(
      'NFC CHECKPOINTS LOADED FROM SUPABASE: '
          '${nfcGameCheckpoints.length}',
    );
  } catch (e, stackTrace) {
    debugPrint('NFC CHECKPOINT LOAD ERROR: $e');
    debugPrint('NFC CHECKPOINT LOAD STACK: $stackTrace');

    nfcGameCheckpoints.clear();
    rethrow;
  } finally {
    _nfcGameCheckpointsLoading = false;
  }
}



// =============================================================
// OPEN NFC CULTURAL CHECKPOINT POPUP
// =============================================================

void showNfcCheckpointDialog(
    BuildContext context,
    Map<String, dynamic> checkpoint,
    ) {
  showDialog(
    context: context,
    barrierDismissible: true,
    barrierColor:
    Colors.black.withValues(alpha: 0.35),
    builder: (dialogContext) {
      final Size screen =
      MediaQuery.sizeOf(dialogContext);

      final double horizontalInset =
      (screen.width * 0.03)
          .clamp(10.0, 18.0);

      final double verticalInset =
      (screen.height * 0.02)
          .clamp(12.0, 24.0);

      return Dialog(
        backgroundColor:
        Colors.transparent,
        insetPadding:
        EdgeInsets.symmetric(
          horizontal:
          horizontalInset,
          vertical:
          verticalInset,
        ),
        child:
        _KyNfcCulturalCheckpointPopup(
          checkpoint: checkpoint,
          onClose: () {
            Navigator.of(
              dialogContext,
            ).pop();
          },
          onStartScan: () {
            Navigator.of(
              dialogContext,
            ).pop();

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    KyNfcScanPage(
                      checkpointId:
                      checkpoint[
                      'checkpointId']
                          ?.toString() ??
                          '',
                      placeName:
                      checkpoint['name']
                          ?.toString() ??
                          'NFC Checkpoint',
                      objectName:
                      checkpoint[
                      'objectName']
                          ?.toString() ??
                          'Checkpoint Object',
                      reward:
                      checkpoint['reward'] is num
                          ? (checkpoint['reward'] as num).toInt()
                          : 10,
                    ),
              ),
            );
          },
        ),
      );
    },
  );
}


// =============================================================
// NFC GAME MAP MARKER
//
// Designed to stand out from normal event pins:
// - warm red/orange gradient
// - NFC symbol
// - sparkle
// - dedicated "NFC GAME" label
// - place-name pill underneath
// =============================================================

class NfcGameMapMarker extends StatelessWidget {
  final String placeLabel;
  final String badgeImageUrl;

  const NfcGameMapMarker({
    super.key,
    required this.placeLabel,
    required this.badgeImageUrl,
  });

  @override
  Widget build(BuildContext context) {
    final double scale =
    _nfcResponsiveScale(
      context,
      min: 0.88,
      max: 1.12,
    );

    final bool hasBadge =
        badgeImageUrl.trim().isNotEmpty;

    return SizedBox(
      width: 84 * scale,
      height: 86 * scale,
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            child: Container(
              width: 58 * scale,
              height: 58 * scale,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.96),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 8 * scale,
                    offset: Offset(
                      0,
                      3 * scale,
                    ),
                  ),
                ],
              ),
              child: hasBadge
                  ? Padding(
                padding: EdgeInsets.all(
                  3 * scale,
                ),
                child: Image.network(
                  badgeImageUrl,
                  width: 52 * scale,
                  height: 52 * scale,
                  fit: BoxFit.contain,
                  errorBuilder: (
                      context,
                      error,
                      stackTrace,
                      ) {
                    return _buildBadgeFallback(
                      scale,
                    );
                  },
                ),
              )
                  : _buildBadgeFallback(
                scale,
              ),
            ),
          ),

          Positioned(
            top: 55 * scale,
            child: Container(
              constraints: BoxConstraints(
                maxWidth: 82 * scale,
              ),
              padding: EdgeInsets.symmetric(
                horizontal: 7 * scale,
                vertical: 4 * scale,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius:
                BorderRadius.circular(999),
                border: Border.all(
                  color: const Color(
                    0xFFD8E4FF,
                  ),
                  width: 1 * scale,
                ),
                boxShadow: [
                  BoxShadow(
                    color:
                    Colors.black.withValues(alpha: 0.12),
                    blurRadius: 5 * scale,
                    offset: Offset(
                      0,
                      2 * scale,
                    ),
                  ),
                ],
              ),
              child: Text(
                placeLabel,
                maxLines: 1,
                overflow:
                TextOverflow.ellipsis,
                textAlign:
                TextAlign.center,
                style: TextStyle(
                  color: const Color(
                    0xFF07156A,
                  ),
                  fontSize: 8.4 * scale,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadgeFallback(
      double scale,
      ) {
    return Container(
      width: 48 * scale,
      height: 48 * scale,
      decoration: const BoxDecoration(
        color: Color(0xFF1155F5),
        shape: BoxShape.circle,
      ),
      child: Icon(
        Icons.nfc_rounded,
        color: Colors.white,
        size: 27 * scale,
      ),
    );
  }
}


// =============================================================
// SMALL INFO CARD USED BY NFC BOTTOM SHEET
// =============================================================

class _KyNfcInfoMiniCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  const _KyNfcInfoMiniCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final double scale =
    _nfcResponsiveScale(context);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 11 * scale,
        vertical: 11 * scale,
      ),
      decoration: BoxDecoration(
        color:
        const Color(0xFFFFFBF6),
        borderRadius:
        BorderRadius.circular(
          16 * scale,
        ),
        border: Border.all(
          color:
          const Color(
            0xFFF0E3CF,
          ),
          width: 1 * scale,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: iconColor,
            size: 20 * scale,
          ),
          SizedBox(
            width: 8 * scale,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color:
                    const Color(
                      0xFF7B87A2,
                    ),
                    fontSize:
                    9.5 * scale,
                    fontWeight:
                    FontWeight
                        .w600,
                  ),
                ),
                SizedBox(
                  height: 2 * scale,
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow:
                  TextOverflow
                      .ellipsis,
                  style: TextStyle(
                    color:
                    const Color(
                      0xFF07156A,
                    ),
                    fontSize:
                    10.5 * scale,
                    fontWeight:
                    FontWeight
                        .w800,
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


// =============================================================
// NFC CULTURAL CHECKPOINT POPUP
// =============================================================

class _KyNfcCulturalCheckpointPopup extends StatelessWidget {
  final Map<String, dynamic> checkpoint;
  final VoidCallback onClose;
  final VoidCallback onStartScan;

  const _KyNfcCulturalCheckpointPopup({
    required this.checkpoint,
    required this.onClose,
    required this.onStartScan,
  });

  @override
  Widget build(BuildContext context) {
    final Size screen =
    MediaQuery.sizeOf(context);

    final double scale =
    _nfcResponsiveScale(context);

    final double maxWidth =
    (screen.width * 0.94)
        .clamp(300.0, 430.0);

    final double maxHeight =
        screen.height * 0.90;

    final String placeName =
        checkpoint['name']?.toString() ??
            'NFC Checkpoint';

    final String objectName =
        checkpoint['objectName']?.toString() ??
            'Checkpoint Object';

    final String whereToFind =
        checkpoint['whereToFind']?.toString() ??
            'Look around this heritage place.';

    final String culturalStory =
        checkpoint['culturalStory']?.toString() ??
            'Explore this place to discover more about its cultural significance.';

    final int reward =
    checkpoint['reward'] is int
        ? checkpoint['reward'] as int
        : 10;

    final String imageUrl =
        checkpoint['imageUrl']?.toString() ??
            '';

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: maxWidth,
        maxHeight: maxHeight,
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: maxWidth,
            decoration:
            BoxDecoration(
              color:
              const Color(
                0xFFFFFCF4,
              ),
              borderRadius:
              BorderRadius
                  .circular(
                28 * scale,
              ),
              border:
              Border.all(
                color:
                const Color(
                  0xFF1155F5,
                ),
                width: 2 * scale,
              ),
              boxShadow: [
                BoxShadow(
                  color:
                  Colors.black
                      .withOpacity(
                    0.16,
                  ),
                  blurRadius:
                  18 * scale,
                  offset: Offset(
                    0,
                    8 * scale,
                  ),
                ),
              ],
            ),
            child:
            SingleChildScrollView(
              physics:
              const BouncingScrollPhysics(),
              padding:
              EdgeInsets.fromLTRB(
                16 * scale,
                12 * scale,
                16 * scale,
                16 * scale,
              ),
              child: Column(
                mainAxisSize:
                MainAxisSize.min,
                children: [
                  Container(
                    width: 64 * scale,
                    height: 5 * scale,
                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xFFD3D7DF,
                      ),
                      borderRadius:
                      BorderRadius
                          .circular(
                        99,
                      ),
                    ),
                  ),

                  SizedBox(
                    height: 16 * scale,
                  ),

                  Container(
                    padding:
                    EdgeInsets.symmetric(
                      horizontal:
                      18 * scale,
                      vertical:
                      9 * scale,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xFF1155F5,
                      ),
                      borderRadius:
                      BorderRadius
                          .circular(
                        16 * scale,
                      ),
                      border:
                      Border.all(
                        color:
                        const Color(
                          0xFF0D45C7,
                        ),
                        width:
                        2 * scale,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color:
                          const Color(
                            0xFF1155F5,
                          ).withOpacity(
                            0.18,
                          ),
                          blurRadius:
                          10 * scale,
                          offset:
                          Offset(
                            0,
                            4 * scale,
                          ),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize:
                      MainAxisSize.min,
                      children: [
                        Icon(
                          Icons
                              .auto_awesome_rounded,
                          color:
                          const Color(
                            0xFFFFD86A,
                          ),
                          size:
                          18 * scale,
                        ),
                        SizedBox(
                          width:
                          8 * scale,
                        ),
                        Flexible(
                          child: Text(
                            'NFC CULTURAL CHECKPOINT',
                            textAlign:
                            TextAlign.center,
                            style:
                            TextStyle(
                              color:
                              Colors.white,
                              fontSize:
                              13 * scale,
                              fontWeight:
                              FontWeight
                                  .w800,
                              letterSpacing:
                              0.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(
                    height: 16 * scale,
                  ),

                  _KyNfcCheckpointPhoto(
                    objectName: objectName,
                    imageUrl: imageUrl,
                  ),

                  SizedBox(
                    height: 14 * scale,
                  ),

                  Row(
                    mainAxisAlignment:
                    MainAxisAlignment
                        .center,
                    children: [
                      Icon(
                        Icons
                            .auto_awesome_rounded,
                        color:
                        const Color(
                          0xFFFFC63C,
                        ),
                        size:
                        22 * scale,
                      ),
                      SizedBox(
                        width:
                        10 * scale,
                      ),
                      Flexible(
                        child: Text(
                          objectName,
                          textAlign:
                          TextAlign.center,
                          style:
                          TextStyle(
                            color:
                            const Color(
                              0xFF0A2C75,
                            ),
                            fontSize:
                            18 * scale,
                            fontWeight:
                            FontWeight
                                .w800,
                          ),
                        ),
                      ),
                      SizedBox(
                        width:
                        10 * scale,
                      ),
                      Icon(
                        Icons
                            .auto_awesome_rounded,
                        color:
                        const Color(
                          0xFFFFC63C,
                        ),
                        size:
                        22 * scale,
                      ),
                    ],
                  ),

                  SizedBox(
                    height: 6 * scale,
                  ),

                  Row(
                    mainAxisAlignment:
                    MainAxisAlignment
                        .center,
                    children: [
                      Icon(
                        Icons
                            .location_on_rounded,
                        color:
                        const Color(
                          0xFF1155F5,
                        ),
                        size:
                        18 * scale,
                      ),
                      SizedBox(
                        width:
                        4 * scale,
                      ),
                      Flexible(
                        child: Text(
                          placeName,
                          textAlign:
                          TextAlign.center,
                          style:
                          TextStyle(
                            color:
                            const Color(
                              0xFF1155F5,
                            ),
                            fontSize:
                            14 * scale,
                            fontWeight:
                            FontWeight
                                .w700,
                          ),
                        ),
                      ),
                    ],
                  ),

                  SizedBox(
                    height: 16 * scale,
                  ),

                  _KyNfcPopupInfoCard(
                    icon:
                    Icons
                        .location_on_rounded,
                    iconBackground:
                    const Color(
                      0xFF43C638,
                    ),
                    title:
                    'Where to Find It',
                    body:
                    whereToFind,
                  ),

                  SizedBox(
                    height: 10 * scale,
                  ),

                  _KyNfcPopupInfoCard(
                    icon:
                    Icons
                        .menu_book_rounded,
                    iconBackground:
                    const Color(
                      0xFF2F78FF,
                    ),
                    title:
                    'Cultural Story',
                    body:
                    culturalStory,
                  ),

                  SizedBox(
                    height: 10 * scale,
                  ),

                  Container(
                    width:
                    double.infinity,
                    padding:
                    EdgeInsets.symmetric(
                      horizontal:
                      14 * scale,
                      vertical:
                      12 * scale,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      Colors.white,
                      borderRadius:
                      BorderRadius
                          .circular(
                        18 * scale,
                      ),
                      border:
                      Border.all(
                        color:
                        const Color(
                          0xFFF2C15E,
                        ),
                        width:
                        1.4 * scale,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width:
                          40 * scale,
                          height:
                          40 * scale,
                          decoration:
                          const BoxDecoration(
                            color:
                            Color(
                              0xFFFFF2BF,
                            ),
                            shape:
                            BoxShape
                                .circle,
                          ),
                          child: Icon(
                            Icons
                                .star_rounded,
                            color:
                            const Color(
                              0xFFF3A300,
                            ),
                            size:
                            24 * scale,
                          ),
                        ),
                        SizedBox(
                          width:
                          12 * scale,
                        ),
                        Text(
                          'Reward',
                          style:
                          TextStyle(
                            color:
                            const Color(
                              0xFF21304D,
                            ),
                            fontSize:
                            12.5 *
                                scale,
                            fontWeight:
                            FontWeight
                                .w500,
                          ),
                        ),
                        SizedBox(
                          width:
                          12 * scale,
                        ),
                        Expanded(
                          child: Text(
                            '+$reward Points',
                            style:
                            TextStyle(
                              color:
                              const Color(
                                0xFF1858DC,
                              ),
                              fontSize:
                              14 * scale,
                              fontWeight:
                              FontWeight
                                  .w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(
                    height: 16 * scale,
                  ),

                  Center(
                    child: FractionallySizedBox(
                      widthFactor: 0.88,
                      child: SizedBox(
                        height:
                        68 * scale,
                        child:
                        Material(
                          color:
                          Colors.transparent,
                          child:
                          InkWell(
                            borderRadius:
                            BorderRadius.circular(
                              21 * scale,
                            ),
                            onTap:
                            onStartScan,
                            child:
                            ClipRRect(
                              borderRadius:
                              BorderRadius.circular(
                                21 * scale,
                              ),
                              child:
                              Image.asset(
                                'assets/images/ky/start_NFC.png',
                                fit:
                                BoxFit.contain,
                                errorBuilder: (
                                    context,
                                    error,
                                    stackTrace,
                                    ) {
                                  return ElevatedButton(
                                    onPressed:
                                    onStartScan,
                                    style:
                                    ElevatedButton.styleFrom(
                                      backgroundColor:
                                      const Color(
                                        0xFF1155F5,
                                      ),
                                      foregroundColor:
                                      Colors.white,
                                      elevation: 0,
                                      shape:
                                      RoundedRectangleBorder(
                                        borderRadius:
                                        BorderRadius.circular(
                                          21 * scale,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                      MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.nfc_rounded,
                                          size:
                                          26 * scale,
                                        ),
                                        SizedBox(
                                          width:
                                          10 * scale,
                                        ),
                                        Text(
                                          'Start NFC Scan',
                                          style:
                                          TextStyle(
                                            fontSize:
                                            16 * scale,
                                            fontWeight:
                                            FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  SizedBox(
                    height: 16 * scale,
                  ),

                  Text(
                    'Find the checkpoint object, then hold your phone near the NFC tag.',
                    textAlign:
                    TextAlign.center,
                    style:
                    TextStyle(
                      color:
                      const Color(
                        0xFF6D7B95,
                      ),
                      fontSize:
                      11 * scale,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),

          Positioned(
            right: 12 * scale,
            top: 56 * scale,
            child: Material(
              color:
              Colors.transparent,
              child: InkWell(
                onTap: onClose,
                borderRadius:
                BorderRadius
                    .circular(
                  999,
                ),
                child:
                Container(
                  width:
                  52 * scale,
                  height:
                  52 * scale,
                  decoration:
                  BoxDecoration(
                    color:
                    const Color(
                      0xFFFFD44C,
                    ),
                    shape:
                    BoxShape.circle,
                    border:
                    Border.all(
                      color:
                      const Color(
                        0xFF1155F5,
                      ),
                      width:
                      3 * scale,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color:
                        Colors.black
                            .withOpacity(
                          0.12,
                        ),
                        blurRadius:
                        8 * scale,
                        offset:
                        Offset(
                          0,
                          3 * scale,
                        ),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons
                        .close_rounded,
                    color:
                    const Color(
                      0xFF07156A,
                    ),
                    size:
                    31 * scale,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


class _KyNfcCheckpointPhoto extends StatelessWidget {
  final String objectName;
  final String imageUrl;

  const _KyNfcCheckpointPhoto({
    required this.objectName,
    required this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    final double scale =
    _nfcResponsiveScale(context);

    final BorderRadius radius =
    BorderRadius.circular(
      24 * scale,
    );

    if (imageUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: radius,
        child: AspectRatio(
          aspectRatio: 16 / 8,
          child: Image.network(
            imageUrl,
            fit: BoxFit.cover,
            errorBuilder:
                (context, error, stackTrace) {
              return _buildPlaceholder(
                context,
                radius,
              );
            },
          ),
        ),
      );
    }

    return _buildPlaceholder(
      context,
      radius,
    );
  }

  Widget _buildPlaceholder(
      BuildContext context,
      BorderRadius radius,
      ) {
    final double scale =
    _nfcResponsiveScale(context);

    return AspectRatio(
      aspectRatio: 16 / 8,
      child: Container(
        width:
        double.infinity,
        decoration:
        BoxDecoration(
          borderRadius: radius,
          gradient:
          const LinearGradient(
            begin:
            Alignment.topCenter,
            end:
            Alignment.bottomCenter,
            colors: [
              Color(
                0xFF8FD1FF,
              ),
              Color(
                0xFFECF7FF,
              ),
            ],
          ),
          border:
          Border.all(
            color:
            const Color(
              0xFF1155F5,
            ),
            width:
            2 * scale,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child:
              FractionallySizedBox(
                widthFactor: 1,
                child:
                Container(
                  height:
                  58 * scale,
                  decoration:
                  BoxDecoration(
                    color:
                    const Color(
                      0xFFD6F0D0,
                    ),
                    borderRadius:
                    BorderRadius
                        .vertical(
                      bottom:
                      Radius.circular(
                        22 * scale,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisSize:
                MainAxisSize.min,
                children: [
                  Container(
                    width:
                    72 * scale,
                    height:
                    72 * scale,
                    decoration:
                    BoxDecoration(
                      color:
                      Colors.white
                          .withOpacity(
                        0.92,
                      ),
                      shape:
                      BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color:
                          Colors.black
                              .withOpacity(
                            0.08,
                          ),
                          blurRadius:
                          8 * scale,
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons
                          .photo_rounded,
                      color:
                      const Color(
                        0xFF1155F5,
                      ),
                      size:
                      36 * scale,
                    ),
                  ),
                  SizedBox(
                    height:
                    10 * scale,
                  ),
                  Padding(
                    padding:
                    EdgeInsets
                        .symmetric(
                      horizontal:
                      16 * scale,
                    ),
                    child: Text(
                      objectName,
                      textAlign:
                      TextAlign
                          .center,
                      maxLines: 2,
                      overflow:
                      TextOverflow
                          .ellipsis,
                      style:
                      TextStyle(
                        color:
                        const Color(
                          0xFF0A2C75,
                        ),
                        fontSize:
                        16 * scale,
                        fontWeight:
                        FontWeight
                            .w800,
                      ),
                    ),
                  ),
                  SizedBox(
                    height:
                    4 * scale,
                  ),
                  Text(
                    'Image placeholder',
                    style:
                    TextStyle(
                      color:
                      const Color(
                        0xFF5E708D,
                      ),
                      fontSize:
                      12 * scale,
                      fontWeight:
                      FontWeight
                          .w600,
                    ),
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


class _KyNfcPopupInfoCard extends StatelessWidget {
  final IconData icon;
  final Color iconBackground;
  final String title;
  final String body;

  const _KyNfcPopupInfoCard({
    required this.icon,
    required this.iconBackground,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final double scale =
    _nfcResponsiveScale(context);

    return Container(
      width: double.infinity,
      padding:
      EdgeInsets.all(
        14 * scale,
      ),
      decoration:
      BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(
          18 * scale,
        ),
        border: Border.all(
          color:
          const Color(
            0xFFE9DEC8,
          ),
          width: 1.2 * scale,
        ),
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Container(
            width: 44 * scale,
            height: 44 * scale,
            decoration:
            BoxDecoration(
              color: iconBackground,
              shape:
              BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 25 * scale,
            ),
          ),
          SizedBox(
            width: 13 * scale,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color:
                    const Color(
                      0xFF0A2C75,
                    ),
                    fontSize:
                    13.5 * scale,
                    fontWeight:
                    FontWeight
                        .w800,
                  ),
                ),
                SizedBox(
                  height: 4 * scale,
                ),
                Text(
                  body,
                  style: TextStyle(
                    color:
                    const Color(
                      0xFF304565,
                    ),
                    fontSize:
                    12 * scale,
                    height: 1.4,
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


class KyNfcScanPage extends StatefulWidget {
  final String checkpointId;
  final String placeName;
  final String objectName;
  final int reward;

  const KyNfcScanPage({
    super.key,
    required this.checkpointId,
    required this.placeName,
    required this.objectName,
    required this.reward,
  });

  @override
  State<KyNfcScanPage> createState() => _KyNfcScanPageState();
}

class _KyNfcScanPageState extends State<KyNfcScanPage> {
  bool _scanFinished = false;
  bool _sessionStarted = false;

  // ============================================================
  // NFC HOW-TO-PLAY ASSETS
  // ============================================================

  static const String _nfcRuleFindTagAsset =
      'assets/images/ky/nfc_rule_find_tag.png';

  static const String _nfcRuleTapPhoneAsset =
      'assets/images/ky/nfc_rule_tap_phone.png';

  static const String _nfcRuleScanAsset =
      'assets/images/ky/nfc_rule_scan.png';

  static const String _nfcRuleUnlockAsset =
      'assets/images/ky/nfc_rule_unlock.png';

  static const String _nfcRuleCloseAsset =
      'assets/images/ky/nfc_rule_close.png';

  static const String _nfcRuleStarAsset =
      'assets/images/ky/nfc_rule_star.png';

  String get checkpointId => widget.checkpointId;
  String get placeName => widget.placeName;
  String get objectName => widget.objectName;
  int get reward => widget.reward;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startNfcScan();
    });
  }

  Future<Map<String, dynamic>?> _findCurrentCheckpoint() async {
    if (nfcGameCheckpoints.isEmpty) {
      await loadNfcGameCheckpoints();
    }

    for (final Map<String, dynamic> checkpoint in nfcGameCheckpoints) {
      if (checkpoint['checkpointId']?.toString() == checkpointId) {
        return checkpoint;
      }
    }

    return null;
  }

  Future<Map<String, dynamic>>
  _saveCompletedCheckpoint() async {
    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      throw StateError(
        'Please sign in before completing an NFC checkpoint.',
      );
    }

    final Map<String, dynamic>? checkpoint =
    await _findCurrentCheckpoint();

    final String databaseCheckpointId =
        checkpoint?['databaseId']?.toString() ?? '';

    if (databaseCheckpointId.isEmpty) {
      throw StateError(
        'Unable to find this NFC checkpoint in Supabase.',
      );
    }

    final dynamic rawResult =
    await DatabaseLink.client.rpc(
      'complete_nfc_checkpoint',
      params: {
        'p_checkpoint_id':
        databaseCheckpointId,
      },
    );

    Map<String, dynamic> result =
    <String, dynamic>{};

    if (rawResult is List &&
        rawResult.isNotEmpty) {
      result =
      Map<String, dynamic>.from(
        rawResult.first as Map,
      );
    } else if (rawResult is Map) {
      result =
      Map<String, dynamic>.from(
        rawResult,
      );
    }

    if (result.isEmpty) {
      throw StateError(
        'The NFC checkpoint result was empty.',
      );
    }

    final bool awarded =
        result['awarded'] == true;

    final bool alreadyCompleted =
        result['already_completed'] == true;

    final int pointsAdded =
        (result['points_added'] as num?)
            ?.toInt() ??
            0;

    final int totalPoints =
        (result['total_points'] as num?)
            ?.toInt() ??
            0;

    final String badgeImagePath =
        result['badge_image_path']
            ?.toString()
            .trim() ??
            '';

    final String badgeImageUrl =
    badgeImagePath.isNotEmpty
        ? DatabaseLink.client.storage
        .from('Badges')
        .getPublicUrl(
      badgeImagePath,
    )
        : checkpoint?['badgeImageUrl']
        ?.toString() ??
        '';

    debugPrint(
      'NFC COMPLETION RESULT: '
          'checkpoint=$checkpointId | '
          'awarded=$awarded | '
          'alreadyCompleted=$alreadyCompleted | '
          'pointsAdded=$pointsAdded | '
          'totalPoints=$totalPoints',
    );

    return <String, dynamic>{
      'awarded': awarded,
      'alreadyCompleted':
      alreadyCompleted,
      'pointsAdded': pointsAdded,
      'totalPoints': totalPoints,
      'badgeImageUrl': badgeImageUrl,
    };
  }

  Future<void> _startNfcScan() async {
    if (_sessionStarted || _scanFinished) return;

    final availability = await NfcManager.instance.checkAvailability();

    if (!mounted) return;

    if (availability != NfcAvailability.enabled) {
      _showNfcUnavailableDialog();
      return;
    }

    _sessionStarted = true;

    try {
      await NfcManager.instance.startSession(
        pollingOptions: const {
          NfcPollingOption.iso14443,
        },
        noPlatformSoundsAndroid: false,
        onDiscovered: (NfcTag tag) async {
          if (_scanFinished) return;

          try {
            final ndef = NdefAndroid.from(tag);

            if (ndef == null) {
              await _showScanError(
                'This NFC tag does not contain a readable NDEF message.',
              );
              return;
            }

            final message =
                ndef.cachedNdefMessage ?? await ndef.getNdefMessage();

            if (message == null || message.records.isEmpty) {
              await _showScanError(
                'No NFC text was found on this sticker.',
              );
              return;
            }

            String? scannedText;

            for (final record in message.records) {
              final text = _decodeTextRecord(record);
              if (text != null && text.isNotEmpty) {
                scannedText = text.trim();
                break;
              }
            }

            if (scannedText == null) {
              await _showScanError(
                'The NFC sticker was detected, but no text record could be read.',
              );
              return;
            }

            final expectedText = 'malaysiago:$checkpointId';

            if (scannedText == expectedText) {
              _scanFinished = true;
              await _stopNfcSession();

              Map<String, dynamic>
              completionResult;

              try {
                completionResult =
                await _saveCompletedCheckpoint();
              } catch (e) {
                _scanFinished = false;

                if (mounted) {
                  await _showScanError(
                    'The NFC tag was correct, but your progress '
                        'could not be saved. Please try again.',
                  );
                }
                return;
              }

              if (!mounted) return;

              final bool alreadyCompleted =
                  completionResult[
                  'alreadyCompleted'] ==
                      true;

              if (alreadyCompleted) {
                final bool? goBackToMap =
                await showDialog<bool>(
                  context: context,
                  barrierDismissible: false,
                  barrierColor:
                  Colors.black.withValues(
                    alpha: 0.58,
                  ),
                  builder: (dialogContext) {
                    return const
                    _NfcAlreadyCompletedDialog();
                  },
                );

                if (!mounted) {
                  return;
                }

                if (goBackToMap == true) {
                  Navigator.of(context).maybePop();
                  return;
                }

                _scanFinished = false;
                return;
              }

              final int pointsAdded =
                  (completionResult[
                  'pointsAdded'] as num?)
                      ?.toInt() ??
                      reward;

              final int totalPoints =
                  (completionResult[
                  'totalPoints'] as num?)
                      ?.toInt() ??
                      0;

              final String badgeImageUrl =
                  completionResult[
                  'badgeImageUrl']
                      ?.toString() ??
                      '';

              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) =>
                      KyNfcScanSuccessPage(
                        placeName:
                        placeName,
                        objectName:
                        objectName,
                        reward:
                        pointsAdded,
                        totalPoints:
                        totalPoints,
                        badgeImageUrl:
                        badgeImageUrl,
                      ),
                ),
              );
            } else {
              await _showWrongCheckpoint();
            }
          } catch (e) {
            debugPrint('NFC READ ERROR: $e');
            await _showScanError(
              'Could not read this NFC sticker. Please try again.',
            );
          }
        },
      );
    } catch (e) {
      _sessionStarted = false;
      if (mounted) {
        debugPrint('NFC START ERROR: $e');
        await _showScanError(
          'Could not start NFC scanning. Please try again.',
        );
      }
    }
  }

  String? _decodeTextRecord(NdefRecord record) {
    // NFC Forum Text RTD:
    // type = "T", payload[0] = status byte,
    // followed by language code, then the actual text.
    if (record.typeNameFormat != TypeNameFormat.wellKnown) return null;
    if (record.type.length != 1 || record.type.first != 0x54) return null;
    if (record.payload.isEmpty) return null;

    final payload = record.payload;
    final status = payload[0];
    final languageLength = status & 0x3F;
    final isUtf16 = (status & 0x80) != 0;

    final textStart = 1 + languageLength;
    if (textStart > payload.length) return null;

    final textBytes = payload.sublist(textStart);

    if (isUtf16) {
      // Our NFC Tools test sticker is expected to use normal UTF-8 text.
      // Returning null keeps the test path strict and predictable.
      return null;
    }

    return utf8.decode(textBytes, allowMalformed: true);
  }

  Future<void> _stopNfcSession() async {
    if (!_sessionStarted) return;
    try {
      await NfcManager.instance.stopSession();
    } catch (_) {
      // Session may already have stopped.
    } finally {
      _sessionStarted = false;
    }
  }


  Future<void> _showStyledNfcDialog({
    required String title,
    required String message,
    required String buttonText,
    Widget? illustration,
    Color buttonColor = const Color(0xFF1155F5),
    Color buttonTextColor = Colors.white,
  }) async {
    if (!mounted) return;

    final double scale =
    _nfcResponsiveScale(context);

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding:
          EdgeInsets.symmetric(
            horizontal: 24 * scale,
            vertical: 24 * scale,
          ),
          child: Container(
            padding: EdgeInsets.fromLTRB(
              24 * scale,
              22 * scale,
              24 * scale,
              24 * scale,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius:
              BorderRadius.circular(30 * scale),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x26000000),
                  blurRadius: 22,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                if (illustration != null) ...[
                  illustration,
                  SizedBox(height: 14 * scale),
                ],
                Text(
                  title,
                  textAlign:
                  TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 24 * scale,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF082A72),
                  ),
                ),
                SizedBox(height: 14 * scale),
                Text(
                  message,
                  textAlign:
                  TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14.5 * scale,
                    height: 1.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF6A7892),
                  ),
                ),
                SizedBox(height: 18 * scale),
                SizedBox(
                  width: double.infinity,
                  height: 54 * scale,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                    },
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      backgroundColor: buttonColor,
                      foregroundColor: buttonTextColor,
                      shape: RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius.circular(
                          18 * scale,
                        ),
                      ),
                    ),
                    child: Text(
                      buttonText,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16 * scale,
                        fontWeight: FontWeight.w800,
                        color: buttonTextColor,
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

  Future<void> _showWrongCheckpoint() async {
    if (!mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor:
      Colors.black.withValues(
        alpha: 0.58,
      ),
      builder: (dialogContext) {
        return const _NfcWrongCheckpointDialog();
      },
    );
  }

  Future<void> _showScanError(String message) async {
    await _showStyledNfcDialog(
      title: 'NFC Scan Problem',
      message: message,
      buttonText: 'OK',
      illustration: Container(
        width: 82 * _nfcResponsiveScale(context),
        height: 82 * _nfcResponsiveScale(context),
        decoration: const BoxDecoration(
          color: Color(0xFFFFF3DA),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.nfc_rounded,
          color: Color(0xFFF39A20),
          size: 46,
        ),
      ),
    );
  }

  void _showNfcUnavailableDialog() {
    _showStyledNfcDialog(
      title: 'Turn On NFC',
      message:
      'NFC is not enabled on this phone. Turn NFC on, then return to this page and try again.',
      buttonText: 'OK',
      illustration: Container(
        width: 82 * _nfcResponsiveScale(context),
        height: 82 * _nfcResponsiveScale(context),
        decoration: const BoxDecoration(
          color: Color(0xFFE9F4FF),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.settings_input_antenna_rounded,
          color: Color(0xFF1155F5),
          size: 44,
        ),
      ),
    );
  }

  void _showHelp(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.58),
      builder: (dialogContext) {
        final Size screen =
        MediaQuery.sizeOf(dialogContext);

        final double horizontalMargin =
        (screen.width * 0.045)
            .clamp(14.0, 24.0);

        final double dialogWidth =
        (screen.width -
            (horizontalMargin * 2))
            .clamp(300.0, 430.0);

        final double dialogScale =
        (dialogWidth / 390.0)
            .clamp(0.82, 1.12);

        final double maxDialogHeight =
            screen.height * 0.84;

        return Dialog(
          backgroundColor:
          Colors.transparent,
          insetPadding:
          EdgeInsets.symmetric(
            horizontal:
            horizontalMargin,
            vertical:
            (screen.height * 0.02)
                .clamp(
              12.0,
              22.0,
            ),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints:
              BoxConstraints(
                maxWidth: dialogWidth,
                maxHeight:
                maxDialogHeight,
              ),
              child: Stack(
                clipBehavior:
                Clip.none,
                children: [
                  Container(
                    width:
                    dialogWidth,
                    margin:
                    EdgeInsets.only(
                      top:
                      30 *
                          dialogScale,
                      right:
                      4 *
                          dialogScale,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xFFFFFCF3,
                      ),
                      borderRadius:
                      BorderRadius
                          .circular(
                        30 *
                            dialogScale,
                      ),
                      border:
                      Border.all(
                        color:
                        const Color(
                          0xFF168EF1,
                        ),
                        width:
                        4 *
                            dialogScale,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color:
                          Colors.black
                              .withOpacity(
                            0.20,
                          ),
                          blurRadius:
                          22 *
                              dialogScale,
                          offset:
                          Offset(
                            0,
                            10 *
                                dialogScale,
                          ),
                        ),
                      ],
                    ),
                    child:
                    ClipRRect(
                      borderRadius:
                      BorderRadius
                          .circular(
                        25 *
                            dialogScale,
                      ),
                      child:
                      SingleChildScrollView(
                        physics:
                        const BouncingScrollPhysics(),
                        padding:
                        EdgeInsets
                            .fromLTRB(
                          18 *
                              dialogScale,
                          92 *
                              dialogScale,
                          18 *
                              dialogScale,
                          22 *
                              dialogScale,
                        ),
                        child:
                        Column(
                          mainAxisSize:
                          MainAxisSize
                              .min,
                          children: [
                            _NfcHowToPlayStep(
                              number: 1,
                              title:
                              'FIND TAG',
                              description:
                              'Look for the NFC checkpoint sign or special object.',
                              assetPath:
                              _nfcRuleFindTagAsset,
                            ),
                            const _NfcHowToPlayDivider(),
                            _NfcHowToPlayStep(
                              number: 2,
                              title:
                              'TAP PHONE',
                              description:
                              'Hold the back of your phone near the NFC tag.',
                              assetPath:
                              _nfcRuleTapPhoneAsset,
                            ),
                            const _NfcHowToPlayDivider(),
                            _NfcHowToPlayStep(
                              number: 3,
                              title: 'SCAN',
                              description:
                              'Keep your phone unlocked and wait for the scan.',
                              assetPath:
                              _nfcRuleScanAsset,
                            ),
                            const _NfcHowToPlayDivider(),
                            _NfcHowToPlayStep(
                              number: 4,
                              title:
                              'UNLOCK',
                              description:
                              'Check in successfully and earn your reward.',
                              assetPath:
                              _nfcRuleUnlockAsset,
                            ),
                            SizedBox(
                              height:
                              18 *
                                  dialogScale,
                            ),
                            Row(
                              mainAxisAlignment:
                              MainAxisAlignment
                                  .center,
                              children: [
                                Image.asset(
                                  _nfcRuleStarAsset,
                                  width:
                                  26 *
                                      dialogScale,
                                  height:
                                  26 *
                                      dialogScale,
                                  fit:
                                  BoxFit.contain,
                                ),
                                SizedBox(
                                  width:
                                  10 *
                                      dialogScale,
                                ),
                                Flexible(
                                  child:
                                  Text(
                                    'EXPLORE. TAP. UNLOCK!',
                                    textAlign:
                                    TextAlign
                                        .center,
                                    style:
                                    TextStyle(
                                      color:
                                      const Color(
                                        0xFF0872D9,
                                      ),
                                      fontSize:
                                      14.5 *
                                          dialogScale,
                                      fontWeight:
                                      FontWeight
                                          .w900,
                                      letterSpacing:
                                      0.15,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width:
                                  10 *
                                      dialogScale,
                                ),
                                Image.asset(
                                  _nfcRuleStarAsset,
                                  width:
                                  26 *
                                      dialogScale,
                                  height:
                                  26 *
                                      dialogScale,
                                  fit:
                                  BoxFit.contain,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  Positioned(
                    top: 0,
                    left:
                    32 *
                        dialogScale,
                    right:
                    32 *
                        dialogScale,
                    child:
                    Container(
                      height:
                      74 *
                          dialogScale,
                      alignment:
                      Alignment
                          .center,
                      decoration:
                      BoxDecoration(
                        gradient:
                        const LinearGradient(
                          begin:
                          Alignment
                              .topLeft,
                          end:
                          Alignment
                              .bottomRight,
                          colors: [
                            Color(
                              0xFF0FA9FF,
                            ),
                            Color(
                              0xFF0874EA,
                            ),
                          ],
                        ),
                        borderRadius:
                        BorderRadius
                            .circular(
                          24 *
                              dialogScale,
                        ),
                        border:
                        Border.all(
                          color:
                          const Color(
                            0xFF0B6FD3,
                          ),
                          width:
                          2 *
                              dialogScale,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                            const Color(
                              0xFF0874EA,
                            ).withOpacity(
                              0.25,
                            ),
                            blurRadius:
                            12 *
                                dialogScale,
                            offset:
                            Offset(
                              0,
                              6 *
                                  dialogScale,
                            ),
                          ),
                        ],
                      ),
                      child: Text(
                        'HOW TO PLAY',
                        textAlign:
                        TextAlign
                            .center,
                        style:
                        TextStyle(
                          color:
                          Colors.white,
                          fontSize:
                          28 *
                              dialogScale,
                          height: 1,
                          fontWeight:
                          FontWeight
                              .w900,
                          letterSpacing:
                          0.3,
                          shadows: const [
                            Shadow(
                              color:
                              Color(
                                0x55000000,
                              ),
                              blurRadius:
                              3,
                              offset:
                              Offset(
                                0,
                                2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  Positioned(
                    top:
                    -10 *
                        dialogScale,
                    right:
                    -8 *
                        dialogScale,
                    child:
                    Material(
                      color:
                      Colors.transparent,
                      child:
                      InkWell(
                        onTap: () {
                          Navigator.pop(
                            dialogContext,
                          );
                        },
                        customBorder:
                        const CircleBorder(),
                        child:
                        SizedBox(
                          width:
                          72 *
                              dialogScale,
                          height:
                          72 *
                              dialogScale,
                          child:
                          Image.asset(
                            _nfcRuleCloseAsset,
                            fit:
                            BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }


  @override
  void dispose() {
    _stopNfcSession();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Size screen =
    MediaQuery.sizeOf(context);

    final double uiScale =
    (screen.width / 390.0)
        .clamp(0.82, 1.16);

    final double cardWidth =
    (screen.width * 0.88)
        .clamp(300.0, 410.0);

    final double horizontalPadding =
    (screen.width * 0.04)
        .clamp(12.0, 20.0);

    return Scaffold(
      backgroundColor: const Color(0xFF18B5F6),
      body: Stack(
        children: [
          // =========================================================
          // PLAYFUL SKY / NATURE BACKGROUND
          // =========================================================

          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF109FF4),
                    Color(0xFF3CC7FA),
                    Color(0xFF79DDF6),
                  ],
                ),
              ),
            ),
          ),

          // Clouds
          Positioned(
            left: -25 * uiScale,
            top: 190 * uiScale,
            child: _NfcCloud(
              width: 150 * uiScale,
              opacity: 0.80,
            ),
          ),
          Positioned(
            right: -35 * uiScale,
            top: 300 * uiScale,
            child: _NfcCloud(
              width: 170 * uiScale,
              opacity: 0.72,
            ),
          ),

          // Green landscape at bottom
          Positioned(
            left: -45 * uiScale,
            right: -45 * uiScale,
            bottom: -40 * uiScale,
            child: Container(
              height: 220 * uiScale,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF9EE553),
                    Color(0xFF54C332),
                    Color(0xFF2AAE2B),
                  ],
                ),
                borderRadius: BorderRadius.vertical(
                  top: Radius.elliptical(
                    360,
                    110,
                  ),
                ),
              ),
            ),
          ),

          // Decorative flowers
          Positioned(
            left: 18 * uiScale,
            bottom: 56 * uiScale,
            child: Icon(
              Icons.local_florist_rounded,
              color:
              const Color(
                0xFFFF70A9,
              ),
              size: 26 * uiScale,
            ),
          ),
          Positioned(
            right: 22 * uiScale,
            bottom: 82 * uiScale,
            child: Icon(
              Icons.local_florist_rounded,
              color:
              const Color(
                0xFFFFC53C,
              ),
              size: 30 * uiScale,
            ),
          ),
          Positioned(
            right: 56 * uiScale,
            bottom: 34 * uiScale,
            child: Icon(
              Icons.local_florist_rounded,
              color:
              const Color(
                0xFFFF77A9,
              ),
              size: 22 * uiScale,
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // =====================================================
                // TOP BAR
                // =====================================================

                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    12 * uiScale,
                    horizontalPadding,
                    4 * uiScale,
                  ),
                  child: Row(
                    mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,
                    children: [
                      _NfcRoundTopButton(
                        backgroundColor:
                        const Color(0xFF1E9A31),
                        icon: Icons.arrow_back_rounded,
                        iconColor: Colors.white,
                        onTap: () {
                          Navigator.maybePop(context);
                        },
                      ),
                      _NfcRoundTopButton(
                        backgroundColor: Colors.white,
                        icon: Icons.question_mark_rounded,
                        iconColor: const Color(0xFF1264D8),
                        onTap: () {
                          _showHelp(context);
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 6),

                // =====================================================
                // MAIN GAME CARD
                // =====================================================

                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      10 * uiScale,
                      horizontalPadding,
                      24 * uiScale,
                    ),
                    child: Center(
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.topCenter,
                        children: [
                          Container(
                            width: cardWidth,
                            margin: EdgeInsets.only(
                              top: 28 * uiScale,
                            ),
                            padding:
                            EdgeInsets.fromLTRB(
                              16 * uiScale,
                              62 * uiScale,
                              16 * uiScale,
                              18 * uiScale,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFCF3),
                              borderRadius:
                              BorderRadius.circular(30),
                              border: Border.all(
                                color:
                                const Color(0xFFF3E5C7),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                  Colors.black.withValues(alpha: 0.13),
                                  blurRadius: 22,
                                  offset:
                                  const Offset(0, 9),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                // =====================================
                                // READY TITLE
                                // =====================================

                                Text(
                                  'Ready to scan!',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: const Color(0xFF071E4A),
                                    fontSize: 24 * uiScale,
                                    fontWeight: FontWeight.w900,
                                    height: 1.08,
                                  ),
                                ),

                                SizedBox(height: 11 * uiScale),

                                Text(
                                  'Find the $objectName and hold your phone near the NFC tag.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: const Color(0xFF303B4F),
                                    fontSize: 11.5 * uiScale,
                                    fontWeight: FontWeight.w500,
                                    height: 1.45,
                                  ),
                                ),

                                SizedBox(height: 18 * uiScale),

                                // =====================================
                                // NFC PHONE ILLUSTRATION
                                // =====================================

                                Stack(
                                  clipBehavior: Clip.none,
                                  alignment: Alignment.center,
                                  children: [
                                    Container(
                                      width: 165 * uiScale,
                                      height: 165 * uiScale,
                                      decoration:
                                      BoxDecoration(
                                        color:
                                        const Color(0xFFE9F8FF),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color:
                                          const Color(0xFFB8EAFF),
                                          width: 14 * uiScale,
                                        ),
                                      ),
                                    ),
                                    Transform.rotate(
                                      angle: -0.045,
                                      child: Container(
                                        width: 88 * uiScale,
                                        height: 130 * uiScale,
                                        decoration:
                                        BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                          BorderRadius.circular(21),
                                          border: Border.all(
                                            color:
                                            const Color(0xFF1061D9),
                                            width: 5 * uiScale,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black
                                                  .withValues(alpha: 0.12),
                                              blurRadius: 7,
                                              offset:
                                              const Offset(0, 4),
                                            ),
                                          ],
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                          MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.wifi_rounded,
                                              color:
                                              const Color(0xFF1264D8),
                                              size: 37 * uiScale,
                                            ),
                                            SizedBox(height: 4 * uiScale),
                                            Text(
                                              'NFC',
                                              style: TextStyle(
                                                color:
                                                const Color(0xFF1264D8),
                                                fontSize: 21 * uiScale,
                                                fontWeight:
                                                FontWeight.w900,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const Positioned(
                                      left: -14,
                                      top: 34,
                                      child: Icon(
                                        Icons.auto_awesome_rounded,
                                        color:
                                        Color(0xFFFFC628),
                                        size: 24,
                                      ),
                                    ),
                                    const Positioned(
                                      right: -12,
                                      bottom: 30,
                                      child: Icon(
                                        Icons.auto_awesome_rounded,
                                        color:
                                        Color(0xFF33B9FF),
                                        size: 19,
                                      ),
                                    ),
                                  ],
                                ),

                                SizedBox(height: 13 * uiScale),

                                // =====================================
                                // CHECKPOINT OBJECT CARD
                                // =====================================

                                Container(
                                  width: double.infinity,
                                  padding:
                                  EdgeInsets.symmetric(
                                    horizontal: 12 * uiScale,
                                    vertical: 11 * uiScale,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                    const Color(0xFFF5FBFF),
                                    borderRadius:
                                    BorderRadius.circular(20),
                                    border: Border.all(
                                      color:
                                      const Color(0xFF69C9F6),
                                      width: 1.8,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 52 * uiScale,
                                        height: 56 * uiScale,
                                        decoration:
                                        BoxDecoration(
                                          color:
                                          const Color(0xFFF1E6CE),
                                          borderRadius:
                                          BorderRadius.circular(12),
                                          border: Border.all(
                                            color:
                                            const Color(0xFFD2B78D),
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.account_balance_rounded,
                                          color:
                                          const Color(0xFF9A7A52),
                                          size: 34 * uiScale,
                                        ),
                                      ),
                                      SizedBox(width: 14 * uiScale),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Checkpoint object:',
                                              style:
                                              TextStyle(
                                                color:
                                                const Color(0xFF1264D8),
                                                fontSize: 11.5 * uiScale,
                                                fontWeight:
                                                FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              objectName,
                                              style:
                                              TextStyle(
                                                color:
                                                const Color(0xFF0A2A68),
                                                fontSize: 15 * uiScale,
                                                fontWeight:
                                                FontWeight.w900,
                                                height: 1.2,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 11),

                                // =====================================
                                // TIP CARD
                                // =====================================

                                Container(
                                  width: double.infinity,
                                  padding:
                                  EdgeInsets.fromLTRB(
                                    14 * uiScale,
                                    11 * uiScale,
                                    14 * uiScale,
                                    11 * uiScale,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                    const Color(0xFFFFF6DA),
                                    borderRadius:
                                    BorderRadius.circular(20),
                                    border: Border.all(
                                      color:
                                      const Color(0xFFE8C66A),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 42 * uiScale,
                                        height: 42 * uiScale,
                                        decoration:
                                        const BoxDecoration(
                                          color:
                                          Color(0xFFFFE477),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.lightbulb_rounded,
                                          color:
                                          const Color(0xFFF3A600),
                                          size: 26 * uiScale,
                                        ),
                                      ),
                                      SizedBox(width: 13 * uiScale),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Tip',
                                              style:
                                              TextStyle(
                                                color:
                                                const Color(0xFF3B2A10),
                                                fontSize: 16 * uiScale,
                                                fontWeight:
                                                FontWeight.w900,
                                              ),
                                            ),
                                            SizedBox(height: 3),
                                            Text(
                                              'Make sure your NFC is ON\nand your phone is unlocked.',
                                              style:
                                              TextStyle(
                                                color:
                                                const Color(0xFF3D3A36),
                                                fontSize: 12.5 * uiScale,
                                                height: 1.35,
                                                fontWeight:
                                                FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),


                              ],
                            ),
                          ),

                          // =================================================
                          // BLUE RIBBON HEADER
                          // =================================================

                          Positioned(
                            top: 0,
                            child: _NfcRibbonHeader(
                              width:
                              cardWidth * 0.80,
                            ),
                          ),
                        ],
                      ),
                    ),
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

// =============================================================
// NFC SCAN SUCCESS PAGE
// =============================================================



// =============================================================
// NFC HOW TO PLAY WIDGETS
// =============================================================

class _NfcHowToPlayStep extends StatelessWidget {
  final int number;
  final String title;
  final String description;
  final String assetPath;

  const _NfcHowToPlayStep({
    required this.number,
    required this.title,
    required this.description,
    required this.assetPath,
  });

  @override
  Widget build(BuildContext context) {
    final double scale =
    (MediaQuery.sizeOf(context).width / 390.0)
        .clamp(0.82, 1.12);

    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: 10 * scale,
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 96 * scale,
            height: 96 * scale,
            child: Image.asset(
              assetPath,
              fit: BoxFit.contain,
            ),
          ),
          SizedBox(
            width: 16 * scale,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  '$number. $title',
                  style: TextStyle(
                    color:
                    const Color(
                      0xFF072D70,
                    ),
                    fontSize:
                    19 * scale,
                    fontWeight:
                    FontWeight.w900,
                    height: 1.08,
                  ),
                ),
                SizedBox(
                  height: 7 * scale,
                ),
                Text(
                  description,
                  style: TextStyle(
                    color:
                    const Color(
                      0xFF253657,
                    ),
                    fontSize:
                    12.5 * scale,
                    fontWeight:
                    FontWeight.w600,
                    height: 1.40,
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

class _NfcHowToPlayDivider extends StatelessWidget {
  const _NfcHowToPlayDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: 4,
      ),
      height: 1.2,
      color: const Color(0xFFE4E1D8),
    );
  }
}

// =============================================================
// NFC SCAN PAGE DECORATIVE WIDGETS
// =============================================================

class _NfcRoundTopButton extends StatelessWidget {
  final Color backgroundColor;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  const _NfcRoundTopButton({
    required this.backgroundColor,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final double scale =
    (MediaQuery.sizeOf(context).width / 390.0)
        .clamp(0.85, 1.14);

    final double buttonSize =
        48 * scale;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder:
        const CircleBorder(),
        child: Container(
          width: buttonSize,
          height: buttonSize,
          decoration:
          BoxDecoration(
            color:
            backgroundColor,
            shape:
            BoxShape.circle,
            border:
            Border.all(
              color:
              Colors.white,
              width:
              3 * scale,
            ),
            boxShadow: [
              BoxShadow(
                color:
                Colors.black
                    .withOpacity(
                  0.16,
                ),
                blurRadius:
                8 * scale,
                offset:
                Offset(
                  0,
                  4 * scale,
                ),
              ),
            ],
          ),
          child: Icon(
            icon,
            color:
            iconColor,
            size:
            28 * scale,
          ),
        ),
      ),
    );
  }
}

class _NfcRibbonHeader extends StatelessWidget {
  final double width;

  const _NfcRibbonHeader({
    required this.width,
  });

  @override
  Widget build(BuildContext context) {
    final double scale =
    (MediaQuery.sizeOf(context).width / 390.0)
        .clamp(0.85, 1.14);

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -18 * scale,
          top: 18 * scale,
          child: Transform.rotate(
            angle: -0.10,
            child: Container(
              width: 46 * scale,
              height: 36 * scale,
              decoration: const BoxDecoration(
                color: Color(0xFF0C72E7),
                borderRadius: BorderRadius.horizontal(
                  left: Radius.circular(7),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: -18 * scale,
          top: 18 * scale,
          child: Transform.rotate(
            angle: 0.10,
            child: Container(
              width: 46 * scale,
              height: 36 * scale,
              decoration: const BoxDecoration(
                color: Color(0xFF0C72E7),
                borderRadius: BorderRadius.horizontal(
                  right: Radius.circular(7),
                ),
              ),
            ),
          ),
        ),
        Container(
          width: width,
          padding: EdgeInsets.symmetric(
            horizontal: 16 * scale,
            vertical: 12 * scale,
          ),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF1778EE),
                Color(0xFF0B5FD4),
              ],
            ),
            borderRadius: BorderRadius.circular(15 * scale),
            border: Border.all(
              color: const Color(0xFF074FAE),
              width: 2 * scale,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 8 * scale,
                offset: Offset(0, 5 * scale),
              ),
            ],
          ),
          child: Text(
            'NFC CHECKPOINT',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 17 * scale,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _NfcCloud extends StatelessWidget {
  final double width;
  final double opacity;

  const _NfcCloud({
    required this.width,
    required this.opacity,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: SizedBox(
        width: width,
        height: width * 0.55,
        child: Stack(
          children: [
            Positioned(
              left: width * 0.10,
              bottom: 0,
              child: Container(
                width: width * 0.72,
                height: width * 0.30,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                  BorderRadius.circular(width),
                ),
              ),
            ),
            Positioned(
              left: width * 0.18,
              bottom: width * 0.08,
              child: Container(
                width: width * 0.30,
                height: width * 0.30,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              left: width * 0.40,
              bottom: width * 0.10,
              child: Container(
                width: width * 0.36,
                height: width * 0.36,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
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
// WRONG NFC CHECKPOINT DIALOG
// =============================================================

class _NfcWrongCheckpointDialog extends StatelessWidget {
  const _NfcWrongCheckpointDialog();

  static const Color _navy =
  Color(0xFF102257);

  static const Color _errorRed =
  Color(0xFFE53935);

  static const Color _greyText =
  Color(0xFF61708F);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor:
      Colors.transparent,
      elevation: 0,
      insetPadding:
      const EdgeInsets.symmetric(
        horizontal: 28,
        vertical: 24,
      ),
      child: Container(
        width:
        double.infinity,
        constraints:
        const BoxConstraints(
          maxWidth: 430,
        ),
        padding:
        const EdgeInsets.fromLTRB(
          24,
          26,
          24,
          22,
        ),
        decoration:
        BoxDecoration(
          color:
          Colors.white,
          borderRadius:
          BorderRadius.circular(
            30,
          ),
          boxShadow:
          const [
            BoxShadow(
              color:
              Color(
                0x33000000,
              ),
              blurRadius:
              30,
              offset:
              Offset(
                0,
                14,
              ),
            ),
          ],
        ),
        child:
        Column(
          mainAxisSize:
          MainAxisSize.min,
          children: [
            // =================================================
            // ERROR TIGER IMAGE
            // Actual file:
            // tiger_with_cross.jpeg
            // =================================================

            SizedBox(
              width:
              142,
              height:
              118,
              child:
              Image.asset(
                'assets/images/ky/tiger_with_cross.jpeg',
                fit:
                BoxFit.contain,
                errorBuilder: (
                    context,
                    error,
                    stackTrace,
                    ) {
                  return const Icon(
                    Icons
                        .cancel_rounded,
                    size:
                    86,
                    color:
                    _errorRed,
                  );
                },
              ),
            ),

            const SizedBox(
              height:
              16,
            ),

            // =================================================
            // TITLE
            // =================================================

            const Text(
              'Wrong Checkpoint',
              textAlign:
              TextAlign.center,
              style:
              TextStyle(
                fontFamily:
                'Poppins',
                color:
                _navy,
                fontSize:
                23,
                height:
                1.2,
                fontWeight:
                FontWeight.w800,
              ),
            ),

            const SizedBox(
              height:
              10,
            ),

            // =================================================
            // MESSAGE
            // No scanned value / expected value shown.
            // =================================================

            const Text(
              'Oops! You scanned the wrong NFC sticker. '
                  'Please scan the correct checkpoint sticker and try again.',
              textAlign:
              TextAlign.center,
              style:
              TextStyle(
                fontFamily:
                'Poppins',
                color:
                _greyText,
                fontSize:
                11.5,
                height:
                1.55,
                fontWeight:
                FontWeight.w500,
              ),
            ),

            const SizedBox(
              height:
              22,
            ),

            // =================================================
            // TRY AGAIN BUTTON
            // =================================================

            SizedBox(
              width:
              double.infinity,
              height:
              52,
              child:
              ElevatedButton(
                onPressed: () {
                  Navigator.of(
                    context,
                  ).pop();
                },
                style:
                ElevatedButton.styleFrom(
                  backgroundColor:
                  _errorRed,
                  foregroundColor:
                  Colors.white,
                  elevation:
                  0,
                  shape:
                  RoundedRectangleBorder(
                    borderRadius:
                    BorderRadius.circular(
                      17,
                    ),
                  ),
                ),
                child:
                const Text(
                  'Try Again',
                  style:
                  TextStyle(
                    fontFamily:
                    'Poppins',
                    fontSize:
                    13.5,
                    fontWeight:
                    FontWeight.w800,
                  ),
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
// ALREADY COMPLETED NFC CHECKPOINT DIALOG
// Same visual language as the Wrong Checkpoint popup.
// =============================================================

class _NfcAlreadyCompletedDialog extends StatelessWidget {
  const _NfcAlreadyCompletedDialog();

  static const Color _navy =
  Color(0xFF102257);

  static const Color _blue =
  Color(0xFF1155F5);

  static const Color _greyText =
  Color(0xFF61708F);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor:
      Colors.transparent,
      elevation: 0,
      insetPadding:
      const EdgeInsets.symmetric(
        horizontal: 28,
        vertical: 24,
      ),
      child: Container(
        width:
        double.infinity,
        constraints:
        const BoxConstraints(
          maxWidth: 430,
        ),
        padding:
        const EdgeInsets.fromLTRB(
          24,
          26,
          24,
          22,
        ),
        decoration:
        BoxDecoration(
          color:
          Colors.white,
          borderRadius:
          BorderRadius.circular(
            30,
          ),
          boxShadow:
          const [
            BoxShadow(
              color:
              Color(
                0x33000000,
              ),
              blurRadius:
              30,
              offset:
              Offset(
                0,
                14,
              ),
            ),
          ],
        ),
        child:
        Column(
          mainAxisSize:
          MainAxisSize.min,
          children: [
            // =================================================
            // TIGER + COMPLETED ELEMENT
            // =================================================

            SizedBox(
              width:
              150,
              height:
              118,
              child:
              Stack(
                alignment:
                Alignment.center,
                children: [
                  Positioned(
                    left: 3,
                    top: 29,
                    child:
                    Container(
                      width:
                      66,
                      height:
                      66,
                      decoration:
                      const BoxDecoration(
                        color:
                        Color(
                          0xFFE8F9EE,
                        ),
                        shape:
                        BoxShape.circle,
                      ),
                      child:
                      const Icon(
                        Icons
                            .check_circle_rounded,
                        color:
                        Color(
                          0xFF20B455,
                        ),
                        size:
                        50,
                      ),
                    ),
                  ),

                  Positioned(
                    right: 0,
                    top: 4,
                    bottom: 0,
                    child:
                    Image.asset(
                      'assets/images/ky/tiger_tip_1.png',
                      width:
                      105,
                      fit:
                      BoxFit.contain,
                      errorBuilder: (
                          context,
                          error,
                          stackTrace,
                          ) {
                        return const Icon(
                          Icons
                              .pets_rounded,
                          color:
                          _blue,
                          size:
                          76,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(
              height:
              16,
            ),

            // =================================================
            // TITLE
            // =================================================

            const Text(
              'Checkpoint Already Completed',
              textAlign:
              TextAlign.center,
              style:
              TextStyle(
                fontFamily:
                'Poppins',
                color:
                _navy,
                fontSize:
                23,
                height:
                1.2,
                fontWeight:
                FontWeight.w800,
              ),
            ),

            const SizedBox(
              height:
              10,
            ),

            // =================================================
            // MESSAGE
            // =================================================

            const Text(
              'You have already unlocked this NFC checkpoint. '
                  'Each checkpoint can only award points once, '
                  'so no extra points were added.',
              textAlign:
              TextAlign.center,
              style:
              TextStyle(
                fontFamily:
                'Poppins',
                color:
                _greyText,
                fontSize:
                11.5,
                height:
                1.55,
                fontWeight:
                FontWeight.w500,
              ),
            ),

            const SizedBox(
              height:
              22,
            ),

            // =================================================
            // BACK TO MAP BUTTON
            // =================================================

            SizedBox(
              width:
              double.infinity,
              height:
              52,
              child:
              ElevatedButton(
                onPressed: () {
                  Navigator.of(
                    context,
                  ).pop(
                    true,
                  );
                },
                style:
                ElevatedButton.styleFrom(
                  backgroundColor:
                  _blue,
                  foregroundColor:
                  Colors.white,
                  elevation:
                  0,
                  shape:
                  RoundedRectangleBorder(
                    borderRadius:
                    BorderRadius.circular(
                      17,
                    ),
                  ),
                ),
                child:
                const Row(
                  mainAxisAlignment:
                  MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons
                          .map_rounded,
                      size:
                      20,
                    ),
                    SizedBox(
                      width:
                      8,
                    ),
                    Text(
                      'Back to Map',
                      style:
                      TextStyle(
                        fontFamily:
                        'Poppins',
                        fontSize:
                        13.5,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
