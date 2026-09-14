import 'package:flutter/material.dart';

import 'database/database_link.dart';

class AdminMiniChallengeHistoryPage extends StatefulWidget {
  const AdminMiniChallengeHistoryPage({
    super.key,
  });

  @override
  State<AdminMiniChallengeHistoryPage> createState() =>
      _AdminMiniChallengeHistoryPageState();
}

class _AdminMiniChallengeHistoryPageState
    extends State<AdminMiniChallengeHistoryPage> {
  static const Color _navy = Color(0xFF102257);
  static const Color _primaryBlue = Color(0xFF2E7CF6);
  static const Color _greyText = Color(0xFF7A8499);
  static const Color _background = Color(0xFFF7F9FC);
  static const Color _border = Color(0xFFE5EAF2);
  static const Color _gold = Color(0xFFE6A100);
  static const Color _purple = Color(0xFF8E5BD9);
  static const String _referenceBucket = 'mini-challenge-reference';

  bool _isLoading = true;
  String? _errorMessage;

  List<_HistoryChallenge> _items = <_HistoryChallenge>[];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final List<dynamic> raw = await DatabaseLink.client
          .from('mini_challenges')
          .select(
        'id, challenge_code, title, location_name, location_address, '
            'points, badge_name, badge_image_path, image_path, active, created_at, deactivated_at',
      )
          .eq('active', false)
          .order('created_at', ascending: false);

      final List<_HistoryChallenge> items = <_HistoryChallenge>[];

      for (final dynamic row in raw) {
        if (row is! Map) {
          continue;
        }

        final Map<String, dynamic> data =
        Map<String, dynamic>.from(row);

        final String imagePath =
            data['image_path']?.toString().trim() ?? '';
        final String badgePath =
            data['badge_image_path']?.toString().trim() ?? '';

        String? imageUrl;
        String? badgeUrl;

        if (imagePath.isNotEmpty) {
          try {
            imageUrl = await DatabaseLink.client.storage
                .from(_referenceBucket)
                .createSignedUrl(
              imagePath,
              60 * 60,
            );
          } catch (e) {
            debugPrint('HISTORY CHALLENGE IMAGE URL ERROR: $e');
          }
        }

        if (badgePath.isNotEmpty) {
          try {
            badgeUrl = await DatabaseLink.client.storage
                .from(_referenceBucket)
                .createSignedUrl(
              badgePath,
              60 * 60,
            );
          } catch (e) {
            debugPrint('HISTORY BADGE IMAGE URL ERROR: $e');
          }
        }

        items.add(
          _HistoryChallenge(
            id: data['id']?.toString() ?? '',
            code: data['challenge_code']?.toString().trim() ?? '',
            title: data['title']?.toString().trim() ?? 'Mini Challenge',
            locationName:
            data['location_name']?.toString().trim() ?? '',
            locationAddress:
            data['location_address']?.toString().trim() ?? '',
            points: data['points'] is num
                ? (data['points'] as num).toInt()
                : 0,
            badgeName:
            data['badge_name']?.toString().trim() ?? '',
            createdAt:
            DateTime.tryParse(
              data['created_at']?.toString() ?? '',
            )?.toLocal(),
            deactivatedAt:
            DateTime.tryParse(
              data['deactivated_at']?.toString() ?? '',
            )?.toLocal(),
            imageUrl: imageUrl,
            badgeUrl: badgeUrl,
          ),
        );
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _items = items;
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('LOAD MINI CHALLENGE HISTORY ERROR: $e');
      debugPrint('LOAD MINI CHALLENGE HISTORY STACK: $stackTrace');

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load challenge history.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _navy,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: const Text(
          'Challenge History',
          style: TextStyle(
            fontFamily: 'Poppins',
            color: _navy,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : _errorMessage != null
          ? _buildErrorState()
          : _items.isEmpty
          ? _buildEmptyState()
          : RefreshIndicator(
        onRefresh: _loadHistory,
        child: ListView.separated(
          physics:
          const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(
            18,
            18,
            18,
            32,
          ),
          itemCount: _items.length,
          separatorBuilder: (_, __) =>
          const SizedBox(height: 14),
          itemBuilder: (context, index) {
            return _buildHistoryCard(
              _items[index],
            );
          },
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 48,
              color: Color(0xFFD64545),
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                color: _greyText,
                fontSize: 12,
                height: 1.45,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _loadHistory,
              icon: const Icon(
                Icons.refresh_rounded,
              ),
              label: const Text(
                'Retry',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return RefreshIndicator(
      onRefresh: _loadHistory,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          24,
          100,
          24,
          24,
        ),
        children: const [
          Icon(
            Icons.history_rounded,
            size: 62,
            color: Color(0xFFA9B4C7),
          ),
          SizedBox(height: 16),
          Text(
            'No challenge history yet',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              color: _navy,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 7),
          Text(
            'Inactive Mini Challenges will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              color: _greyText,
              fontSize: 11.5,
              height: 1.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryCard(
      _HistoryChallenge item,
      ) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _border,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 7.5,
            child: item.imageUrl == null
                ? _imagePlaceholder()
                : GestureDetector(
              onTap: () {
                _openFullImage(
                  imageUrl: item.imageUrl!,
                  title: item.title,
                );
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    item.imageUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (
                        context,
                        error,
                        stackTrace,
                        ) {
                      return _imagePlaceholder();
                    },
                  ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(
                          alpha: 0.45,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.open_in_full_rounded,
                        color: Colors.white,
                        size: 17,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              15,
              13,
              15,
              15,
            ),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          color: _navy,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const _InactivePill(),
                  ],
                ),
                if (item.code.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    item.code,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      color: _greyText,
                      fontSize: 9.7,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (item.locationName.isNotEmpty) ...[
                  const SizedBox(height: 9),
                  _HistoryInfoRow(
                    icon: Icons.place_rounded,
                    text: item.locationName,
                  ),
                ],
                if (item.locationAddress.isNotEmpty &&
                    item.locationAddress !=
                        item.locationName) ...[
                  const SizedBox(height: 5),
                  _HistoryInfoRow(
                    icon: Icons.signpost_outlined,
                    text: item.locationAddress,
                  ),
                ],
                if (item.createdAt != null) ...[
                  const SizedBox(height: 5),
                  _HistoryInfoRow(
                    icon: Icons.schedule_rounded,
                    text:
                    'Created ${_formatDate(item.createdAt!)}',
                  ),
                ],
                const SizedBox(height: 5),
                _HistoryInfoRow(
                  icon: Icons.pause_circle_outline_rounded,
                  text: item.deactivatedAt == null
                      ? 'Inactivated time unavailable'
                      : 'Inactivated ${_formatDateTime(item.deactivatedAt!)}',
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment:
                  WrapCrossAlignment.center,
                  children: [
                    _HistoryPill(
                      icon: Icons.star_rounded,
                      label: '+${item.points} Points',
                      color: _gold,
                    ),
                    if (item.badgeName.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (item.badgeUrl != null) ...[
                            GestureDetector(
                              onTap: () {
                                _openFullImage(
                                  imageUrl: item.badgeUrl!,
                                  title: item.badgeName.isEmpty
                                      ? 'Badge'
                                      : item.badgeName,
                                );
                              },
                              child: ClipOval(
                                child: Image.network(
                                  item.badgeUrl!,
                                  width: 28,
                                  height: 28,
                                  fit: BoxFit.cover,
                                  errorBuilder: (
                                      context,
                                      error,
                                      stackTrace,
                                      ) {
                                    return const SizedBox.shrink();
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          _HistoryPill(
                            icon: Icons.workspace_premium_rounded,
                            label: item.badgeName,
                            color: _purple,
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openFullImage({
    required String imageUrl,
    required String title,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _FullScreenImagePage(
          imageUrl: imageUrl,
          title: title,
        ),
      ),
    );
  }

  String _formatDateTime(
      DateTime value,
      ) {
    final int hour = value.hour % 12 == 0
        ? 12
        : value.hour % 12;

    final String minute =
    value.minute.toString().padLeft(2, '0');

    final String period =
    value.hour >= 12 ? 'PM' : 'AM';

    return '${_formatDate(value)} • $hour:$minute $period';
  }

  Widget _imagePlaceholder() {
    return Container(
      color: const Color(0xFFF0F4FA),
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_not_supported_outlined,
        color: Color(0xFF98A7BD),
        size: 42,
      ),
    );
  }

  String _formatDate(
      DateTime value,
      ) {
    const List<String> months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${value.day} ${months[value.month - 1]} ${value.year}';
  }
}

class _HistoryChallenge {
  const _HistoryChallenge({
    required this.id,
    required this.code,
    required this.title,
    required this.locationName,
    required this.locationAddress,
    required this.points,
    required this.badgeName,
    required this.createdAt,
    required this.deactivatedAt,
    required this.imageUrl,
    required this.badgeUrl,
  });

  final String id;
  final String code;
  final String title;
  final String locationName;
  final String locationAddress;
  final int points;
  final String badgeName;
  final DateTime? createdAt;
  final DateTime? deactivatedAt;
  final String? imageUrl;
  final String? badgeUrl;
}

class _FullScreenImagePage extends StatelessWidget {
  const _FullScreenImagePage({
    required this.imageUrl,
    required this.title,
  });

  final String imageUrl;
  final String title;

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 5.0,
          child: Image.network(
            imageUrl,
            width: double.infinity,
            fit: BoxFit.contain,
            loadingBuilder: (
                context,
                child,
                progress,
                ) {
              if (progress == null) {
                return child;
              }

              return const Center(
                child: CircularProgressIndicator(
                  color: Colors.white,
                ),
              );
            },
            errorBuilder: (
                context,
                error,
                stackTrace,
                ) {
              return const Center(
                child: Icon(
                  Icons.broken_image_outlined,
                  color: Colors.white70,
                  size: 54,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _InactivePill extends StatelessWidget {
  const _InactivePill();

  @override
  Widget build(
      BuildContext context,
      ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F3F7),
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.circle,
            size: 7,
            color: Color(0xFF8B95A8),
          ),
          SizedBox(width: 5),
          Text(
            'INACTIVE',
            style: TextStyle(
              fontFamily: 'Poppins',
              color: Color(0xFF7A8499),
              fontSize: 8.7,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryInfoRow extends StatelessWidget {
  const _HistoryInfoRow({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(
      BuildContext context,
      ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 17,
          color: const Color(0xFF6F95CF),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontFamily: 'Poppins',
              color: Color(0xFF6F7890),
              fontSize: 10.7,
              height: 1.4,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _HistoryPill extends StatelessWidget {
  const _HistoryPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(
      BuildContext context,
      ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 15,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Poppins',
              color: color,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
