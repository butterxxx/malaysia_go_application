import 'package:flutter/material.dart';
import 'event_model.dart';

class KyEventCard extends StatelessWidget {
  final KyEventModel event;
  final VoidCallback onTap;
  final bool expandedMode;

  final bool isWishlisted;
  final VoidCallback? onWishlistTap;

  const KyEventCard({
    super.key,
    required this.event,
    required this.onTap,
    this.expandedMode = false,
    this.isWishlisted = false,
    this.onWishlistTap,
  });

  @override
  Widget build(BuildContext context) {
    final double imageWidth =
        expandedMode ? 112 : 96;

    final double cardHeight =
        expandedMode ? 134 : 112;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: cardHeight,
        margin: const EdgeInsets.fromLTRB(
          12,
          0,
          12,
          9,
        ),
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius:
              BorderRadius.circular(15),
          border: Border.all(
            color:
                const Color(0xFFE4E7EE),
          ),
          boxShadow: [
            BoxShadow(
              color:
                  Colors.black.withOpacity(
                0.035,
              ),
              blurRadius: 8,
              offset:
                  const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // =================================================
            // EVENT IMAGE
            // Supabase Storage / Network Image
            // =================================================

            ClipRRect(
              borderRadius:
                  BorderRadius.circular(11),
              child: SizedBox(
                width: imageWidth,
                height: double.infinity,
                child:
                    _KyEventNetworkImage(
                  imageUrl:
                      event.image,
                ),
              ),
            ),

            const SizedBox(width: 10),

            // =================================================
            // EVENT INFORMATION
            // =================================================

            Expanded(
              child: Column(
                mainAxisAlignment:
                    MainAxisAlignment.center,
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  // =================================================
                  // TITLE + WISHLIST HEART
                  // =================================================

                  Row(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          event.title,
                          maxLines: 2,
                          overflow:
                              TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize:
                                expandedMode
                                    ? 13.5
                                    : 12.5,
                            height: 1.2,
                            fontWeight:
                                FontWeight.w700,
                            color:
                                const Color(
                              0xFF07156A,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 4),

                      GestureDetector(
                        behavior:
                            HitTestBehavior.opaque,
                        onTap:
                            onWishlistTap,
                        child: Padding(
                          padding:
                              const EdgeInsets.all(
                            3,
                          ),
                          child:
                              AnimatedSwitcher(
                            duration:
                                const Duration(
                              milliseconds:
                                  160,
                            ),
                            child: Icon(
                              isWishlisted
                                  ? Icons
                                      .favorite_rounded
                                  : Icons
                                      .favorite_border_rounded,
                              key:
                                  ValueKey<bool>(
                                isWishlisted,
                              ),
                              size: 20,
                              color:
                                  isWishlisted
                                      ? const Color(
                                          0xFFE53935,
                                        )
                                      : const Color(
                                          0xFF8490A6,
                                        ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 5),

                  // =================================================
                  // CATEGORY
                  // =================================================

                  Container(
                    constraints:
                        const BoxConstraints(
                      maxWidth: 185,
                    ),
                    padding:
                        const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration:
                        BoxDecoration(
                      color:
                          const Color(
                        0xFFE8EFFF,
                      ),
                      borderRadius:
                          BorderRadius.circular(
                        20,
                      ),
                    ),
                    child: Text(
                      event.category,
                      maxLines: 1,
                      overflow:
                          TextOverflow.ellipsis,
                      style:
                          const TextStyle(
                        fontSize: 9.5,
                        fontWeight:
                            FontWeight.w600,
                        color:
                            Color(
                          0xFF1552EE,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 6),

                  // =================================================
                  // DATE + TIME
                  // =================================================

                  _KyEventInfoRow(
                    icon:
                        Icons.calendar_month_outlined,
                    text:
                        '${event.date} • ${event.time}',
                  ),

                  const SizedBox(height: 4),

                  // =================================================
                  // LOCATION
                  // =================================================

                  _KyEventInfoRow(
                    icon:
                        Icons.location_on_outlined,
                    text:
                        event.location,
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

// =============================================================
// NETWORK EVENT IMAGE
// =============================================================

class _KyEventNetworkImage extends StatelessWidget {
  final String imageUrl;

  const _KyEventNetworkImage({
    required this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    // 如果 Supabase image_url 是空的
    if (imageUrl.trim().isEmpty) {
      return const _KyImagePlaceholder();
    }

    return Image.network(
      imageUrl,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,

      // =========================================================
      // IMAGE LOADING
      // =========================================================

      loadingBuilder: (
        context,
        child,
        loadingProgress,
      ) {
        if (loadingProgress == null) {
          return child;
        }

        double? progressValue;

        final int? expectedTotalBytes =
            loadingProgress.expectedTotalBytes;

        if (expectedTotalBytes != null &&
            expectedTotalBytes > 0) {
          progressValue =
              loadingProgress.cumulativeBytesLoaded /
                  expectedTotalBytes;
        }

        return Container(
          color: const Color(0xFFEFF3FA),
          alignment: Alignment.center,
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              value: progressValue,
              color: const Color(0xFF1155F5),
            ),
          ),
        );
      },

      // =========================================================
      // IMAGE ERROR
      // =========================================================

      errorBuilder: (
        context,
        error,
        stackTrace,
      ) {
        debugPrint(
          'EVENT IMAGE ERROR: $imageUrl',
        );

        debugPrint(
          'EVENT IMAGE DETAILS: $error',
        );

        return const _KyImagePlaceholder();
      },
    );
  }
}


// =============================================================
// IMAGE PLACEHOLDER
// =============================================================

class _KyImagePlaceholder extends StatelessWidget {
  const _KyImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: const Color(0xFFEFF3FA),
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_not_supported_outlined,
        color: Color(0xFF8290AF),
        size: 26,
      ),
    );
  }
}


// =============================================================
// SMALL INFO ROW
// =============================================================

class _KyEventInfoRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _KyEventInfoRow({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 13,
          color: const Color(0xFF4866C5),
        ),

        const SizedBox(width: 4),

        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.5,
              color: Color(0xFF243476),
            ),
          ),
        ),
      ],
    );
  }
}