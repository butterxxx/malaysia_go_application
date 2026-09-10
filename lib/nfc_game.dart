import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:nfc_manager/ndef_record.dart';
import 'nfc_success_page.dart';

// =============================================================
// NFC GAME CHECKPOINT DATA
// =============================================================

final List<Map<String, dynamic>> nfcGameCheckpoints = [
  {
    'checkpointId': 'nfc_komtar',
    'name': 'KOMTAR',
    'shortName': 'KOMTAR',
    'objectName': 'Heritage Murals',
    'whereToFind': 'Look around the public attraction area inside KOMTAR.',
    'culturalStory':
    "KOMTAR is one of Penang's best-known landmarks and reflects the city's urban growth, community life and modern identity.",
    'reward': 10,
    'latitude': 5.41465,
    'longitude': 100.33068,
    'imageUrl': '',
  },
  {
    'checkpointId': 'nfc_kuan_yin_temple',
    'name': 'Goddess of Mercy Temple',
    'shortName': 'Goddess of Mercy Temple',
    'objectName': 'Guardian Lion Statues',
    'whereToFind': 'Near the temple entrance.',
    'culturalStory':
    'Guardian lions protect sacred spaces and symbolize strength, dignity, and good fortune.',
    'reward': 10,
    'latitude': 5.41845,
    'longitude': 100.33880,
    'imageUrl': '',
  },
  {
    'checkpointId': 'nfc_chew_jetty',
    'name': 'Chew Jetty',
    'shortName': 'Chew Jetty',
    'objectName': 'Clan Jetty Walkway',
    'whereToFind': 'Walk further into the jetty and look inside the wooden boardwalk area.',
    'culturalStory':
    "Chew Jetty is part of Penang's historic waterfront settlement and reflects the everyday life of early Chinese clan communities.",
    'reward': 10,
    'latitude': 5.41270,
    'longitude': 100.33980,
    'imageUrl': '',
  },
  {
    'checkpointId': 'nfc_penang_hill',
    'name': 'Penang Hill',
    'shortName': 'Penang Hill',
    'objectName': 'Hilltop Heritage Spot',
    'whereToFind': 'Search around the main attraction zone after reaching the top station.',
    'culturalStory':
    'Penang Hill is a famous heritage destination known for its cool climate, colonial history and panoramic view of the island.',
    'reward': 10,
    'latitude': 5.41785,
    'longitude': 100.26978,
    'imageUrl': '',
  },
  {
    'checkpointId': 'nfc_beach_street',
    'name': 'Beach Street',
    'shortName': 'Beach Street',
    'objectName': 'Historic Street Landmark',
    'whereToFind': 'Look along the heritage street area near the historic buildings.',
    'culturalStory':
    "Beach Street is one of George Town's important heritage streets and represents the area's trading history and multicultural character.",
    'reward': 10,
    'latitude': 5.41827,
    'longitude': 100.34315,
    'imageUrl': '',
  },
];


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
    barrierColor: Colors.black.withOpacity(0.35),
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 20,
        ),
        child: _KyNfcCulturalCheckpointPopup(
          checkpoint: checkpoint,
          onClose: () {
            Navigator.of(dialogContext).pop();
          },
          onStartScan: () {
            Navigator.of(dialogContext).pop();

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => KyNfcScanPage(
                  checkpointId:
                  checkpoint['checkpointId']?.toString() ?? '',
                  placeName:
                  checkpoint['name']?.toString() ??
                      'NFC Checkpoint',
                  objectName:
                  checkpoint['objectName']?.toString() ??
                      'Checkpoint Object',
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

  const NfcGameMapMarker({
    required this.placeLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      children: [
        // NFC GAME banner label
        Positioned(
          top: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 9,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFFFF3B30),
                  Color(0xFFFF8A22),
                ],
              ),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: Colors.white,
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.18),
                  blurRadius: 7,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 11,
                  color: Colors.white,
                ),
                SizedBox(width: 4),
                Text(
                  'NFC GAME',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.45,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Main NFC pin circle
        Positioned(
          top: 24,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFFF4A3C),
                  Color(0xFFFF8B27),
                ],
              ),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white,
                width: 3,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF5839)
                      .withOpacity(0.32),
                  blurRadius: 10,
                  spreadRadius: 1,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  Icons.nfc_rounded,
                  color: Colors.white,
                  size: 25,
                ),
                Positioned(
                  right: 3,
                  top: 3,
                  child: Icon(
                    Icons.star_rounded,
                    color: Color(0xFFFFE778),
                    size: 12,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Pin point
        Positioned(
          top: 61,
          child: Transform.rotate(
            angle: 0.785398,
            child: Container(
              width: 13,
              height: 13,
              decoration: const BoxDecoration(
                color: Color(0xFFFF6A30),
              ),
            ),
          ),
        ),

        // Place label
        Positioned(
          top: 69,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 126,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: const Color(0xFFFFC1AE),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.12),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                placeLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF07156A),
                  fontSize: 8.7,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ],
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
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 11,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFF0E3CF),
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: iconColor,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF7B87A2),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF07156A),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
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
    final String placeName =
        checkpoint['name']?.toString() ?? 'NFC Checkpoint';

    final String objectName =
        checkpoint['objectName']?.toString() ?? 'Checkpoint Object';

    final String whereToFind =
        checkpoint['whereToFind']?.toString() ??
            'Look around this heritage place.';

    final String culturalStory =
        checkpoint['culturalStory']?.toString() ??
            'Explore this place to discover more about its cultural significance.';

    final int reward = checkpoint['reward'] is int
        ? checkpoint['reward'] as int
        : 10;

    final String imageUrl =
        checkpoint['imageUrl']?.toString() ?? '';

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(
            maxWidth: 410,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFCF4),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: const Color(0xFF1E7B74),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.16),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD3D7DF),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E8B80),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFF157168),
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF1E8B80).withOpacity(0.18),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          color: Color(0xFFFFD86A),
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'NFC CULTURAL CHECKPOINT',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _KyNfcCheckpointPhoto(
                    objectName: objectName,
                    imageUrl: imageUrl,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        color: Color(0xFFFFC63C),
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          objectName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF0A2C75),
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Icon(
                        Icons.auto_awesome_rounded,
                        color: Color(0xFFFFC63C),
                        size: 22,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        color: Color(0xFF1E8B80),
                        size: 18,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          placeName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF1E8B80),
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _KyNfcPopupInfoCard(
                    icon: Icons.location_on_rounded,
                    iconBackground: const Color(0xFF43C638),
                    title: 'Where to Find It',
                    body: whereToFind,
                  ),
                  const SizedBox(height: 10),
                  _KyNfcPopupInfoCard(
                    icon: Icons.menu_book_rounded,
                    iconBackground: const Color(0xFF2F78FF),
                    title: 'Cultural Story',
                    body: culturalStory,
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xFFF2C15E),
                        width: 1.4,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFFF2BF),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFF3A300),
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'Reward',
                          style: TextStyle(
                            color: Color(0xFF21304D),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '+$reward Points',
                          style: const TextStyle(
                            color: Color(0xFF1858DC),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 58,
                    child: ElevatedButton(
                      onPressed: onStartScan,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF12B528),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(21),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.nfc_rounded,
                            size: 26,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Start NFC Scan',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Find the checkpoint object, then hold your phone near the NFC tag.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF6D7B95),
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          right: 12,
          top: 56,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onClose,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFD44C),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFF1E8B80),
                    width: 3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.close_rounded,
                  color: Color(0xFF1C5F64),
                  size: 31,
                ),
              ),
            ),
          ),
        ),
      ],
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
    final BorderRadius radius = BorderRadius.circular(24);

    if (imageUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: radius,
        child: AspectRatio(
          aspectRatio: 16 / 8,
          child: Image.network(
            imageUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) {
              return _buildPlaceholder(radius);
            },
          ),
        ),
      );
    }

    return _buildPlaceholder(radius);
  }

  Widget _buildPlaceholder(BorderRadius radius) {
    return Container(
      width: double.infinity,
      height: 190,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF8FD1FF),
            Color(0xFFECF7FF),
          ],
        ),
        border: Border.all(
          color: const Color(0xFF1E8B80),
          width: 2,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: 58,
              decoration: const BoxDecoration(
                color: Color(0xFFD6F0D0),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(22),
                ),
              ),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.92),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.photo_rounded,
                    color: Color(0xFF1E8B80),
                    size: 36,
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    objectName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF0A2C75),
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Image placeholder',
                  style: TextStyle(
                    color: Color(0xFF5E708D),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE9DEC8),
          width: 1.2,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconBackground,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 25,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF0A2C75),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(
                    color: Color(0xFF304565),
                    fontSize: 12,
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

  const KyNfcScanPage({
    super.key,
    required this.checkpointId,
    required this.placeName,
    required this.objectName,
  });

  @override
  State<KyNfcScanPage> createState() => _KyNfcScanPageState();
}

class _KyNfcScanPageState extends State<KyNfcScanPage> {
  bool _scanFinished = false;
  bool _sessionStarted = false;

  String get checkpointId => widget.checkpointId;
  String get placeName => widget.placeName;
  String get objectName => widget.objectName;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startNfcScan();
    });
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

              if (!mounted) return;

              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => KyNfcScanSuccessPage(
                    placeName: placeName,
                    objectName: objectName,
                    reward: 10,
                  ),
                ),
              );
            } else {
              await _showWrongCheckpoint(
                scannedText: scannedText,
                expectedText: expectedText,
              );
            }
          } catch (e) {
            await _showScanError('Could not read this NFC sticker.\n$e');
          }
        },
      );
    } catch (e) {
      _sessionStarted = false;
      if (mounted) {
        await _showScanError('Could not start NFC scanning.\n$e');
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

  Future<void> _showWrongCheckpoint({
    required String scannedText,
    required String expectedText,
  }) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: Color(0xFFF39A20),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Wrong checkpoint',
                  style: TextStyle(
                    color: Color(0xFF071E4A),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'This sticker belongs to another checkpoint.\n\n'
                'Scanned: $scannedText\n'
                'Expected: $expectedText',
            style: const TextStyle(
              color: Color(0xFF40506B),
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'Try again',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showScanError(String message) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'NFC scan problem',
            style: TextStyle(
              color: Color(0xFF071E4A),
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Text(
            message,
            style: const TextStyle(
              color: Color(0xFF40506B),
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'OK',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showNfcUnavailableDialog() {
    if (!mounted) return;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'Turn on NFC',
            style: TextStyle(
              color: Color(0xFF071E4A),
              fontWeight: FontWeight.w800,
            ),
          ),
          content: const Text(
            'NFC is not enabled on this phone. Turn NFC on, then return to this page and try again.',
            style: TextStyle(
              color: Color(0xFF40506B),
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'OK',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showHelp(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.help_rounded,
                color: Color(0xFF1264D8),
              ),
              SizedBox(width: 8),
              Text(
                'NFC Help',
                style: TextStyle(
                  color: Color(0xFF071E4A),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          content: const Text(
            'Turn on NFC in your phone settings, keep your phone unlocked, '
                'then slowly move the back of your phone close to the NFC tag.',
            style: TextStyle(
              color: Color(0xFF40506B),
              height: 1.45,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text(
                'Got it',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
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
    final Size screen = MediaQuery.sizeOf(context);
    final double cardWidth =
    screen.width > 430 ? 350 : screen.width - 48;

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
            left: -25,
            top: 190,
            child: _NfcCloud(
              width: 150,
              opacity: 0.80,
            ),
          ),
          Positioned(
            right: -35,
            top: 300,
            child: _NfcCloud(
              width: 170,
              opacity: 0.72,
            ),
          ),

          // Green landscape at bottom
          Positioned(
            left: -45,
            right: -45,
            bottom: -40,
            child: Container(
              height: 220,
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
          const Positioned(
            left: 18,
            bottom: 56,
            child: Icon(
              Icons.local_florist_rounded,
              color: Color(0xFFFF70A9),
              size: 26,
            ),
          ),
          const Positioned(
            right: 22,
            bottom: 82,
            child: Icon(
              Icons.local_florist_rounded,
              color: Color(0xFFFFC53C),
              size: 30,
            ),
          ),
          const Positioned(
            right: 56,
            bottom: 34,
            child: Icon(
              Icons.local_florist_rounded,
              color: Color(0xFFFF77A9),
              size: 22,
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // =====================================================
                // TOP BAR
                // =====================================================

                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    16,
                    12,
                    16,
                    4,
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
                    padding: const EdgeInsets.fromLTRB(
                      16,
                      10,
                      16,
                      24,
                    ),
                    child: Center(
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.topCenter,
                        children: [
                          Container(
                            width: cardWidth,
                            margin: const EdgeInsets.only(
                              top: 28,
                            ),
                            padding:
                            const EdgeInsets.fromLTRB(
                              16,
                              62,
                              16,
                              18,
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
                                  Colors.black.withOpacity(0.13),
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

                                const Text(
                                  'Ready to scan!',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFF071E4A),
                                    fontSize: 24,
                                    fontWeight: FontWeight.w900,
                                    height: 1.08,
                                  ),
                                ),

                                const SizedBox(height: 11),

                                Text(
                                  'Find the $objectName and hold your phone near the NFC tag.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFF303B4F),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    height: 1.45,
                                  ),
                                ),

                                const SizedBox(height: 18),

                                // =====================================
                                // NFC PHONE ILLUSTRATION
                                // =====================================

                                Stack(
                                  clipBehavior: Clip.none,
                                  alignment: Alignment.center,
                                  children: [
                                    Container(
                                      width: 165,
                                      height: 165,
                                      decoration:
                                      BoxDecoration(
                                        color:
                                        const Color(0xFFE9F8FF),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color:
                                          const Color(0xFFB8EAFF),
                                          width: 14,
                                        ),
                                      ),
                                    ),
                                    Transform.rotate(
                                      angle: -0.045,
                                      child: Container(
                                        width: 88,
                                        height: 130,
                                        decoration:
                                        BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                          BorderRadius.circular(21),
                                          border: Border.all(
                                            color:
                                            const Color(0xFF1061D9),
                                            width: 5,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black
                                                  .withOpacity(0.12),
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
                                            const Icon(
                                              Icons.wifi_rounded,
                                              color:
                                              Color(0xFF1264D8),
                                              size: 37,
                                            ),
                                            const SizedBox(height: 4),
                                            const Text(
                                              'NFC',
                                              style: TextStyle(
                                                color:
                                                Color(0xFF1264D8),
                                                fontSize: 21,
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

                                const SizedBox(height: 13),

                                // =====================================
                                // CHECKPOINT OBJECT CARD
                                // =====================================

                                Container(
                                  width: double.infinity,
                                  padding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 11,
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
                                        width: 52,
                                        height: 56,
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
                                        child: const Icon(
                                          Icons.account_balance_rounded,
                                          color:
                                          Color(0xFF9A7A52),
                                          size: 34,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'Checkpoint object:',
                                              style:
                                              TextStyle(
                                                color:
                                                Color(0xFF1264D8),
                                                fontSize: 11.5,
                                                fontWeight:
                                                FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              objectName,
                                              style:
                                              const TextStyle(
                                                color:
                                                Color(0xFF0A2A68),
                                                fontSize: 15,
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
                                  const EdgeInsets.fromLTRB(
                                    14,
                                    11,
                                    14,
                                    11,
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
                                        width: 42,
                                        height: 42,
                                        decoration:
                                        const BoxDecoration(
                                          color:
                                          Color(0xFFFFE477),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.lightbulb_rounded,
                                          color:
                                          Color(0xFFF3A600),
                                          size: 26,
                                        ),
                                      ),
                                      const SizedBox(width: 13),
                                      const Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Tip',
                                              style:
                                              TextStyle(
                                                color:
                                                Color(0xFF3B2A10),
                                                fontSize: 16,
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
                                                Color(0xFF3D3A36),
                                                fontSize: 12.5,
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
                              cardWidth > 340 ? 280 : 260,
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
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: backgroundColor,
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white,
              width: 3,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.16),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(
            icon,
            color: iconColor,
            size: 28,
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
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -18,
          top: 18,
          child: Transform.rotate(
            angle: -0.10,
            child: Container(
              width: 46,
              height: 36,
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
          right: -18,
          top: 18,
          child: Transform.rotate(
            angle: 0.10,
            child: Container(
              width: 46,
              height: 36,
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
          padding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF1778EE),
                Color(0xFF0B5FD4),
              ],
            ),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: const Color(0xFF074FAE),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.18),
                blurRadius: 8,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: const Text(
            'NFC CHECKPOINT',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 17,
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


