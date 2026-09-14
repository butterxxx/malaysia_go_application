import 'package:flutter/material.dart';

import '../controllers/transport_saved_routes_controller.dart';
import '../models/transport_saved_route_model.dart';
import '../utils/transport_module_colors.dart';

class TransportSavedRoutesWidget extends StatelessWidget {
  final TransportSavedRoutesController controller;

  final ValueChanged<TransportSavedRouteTab> onTabChanged;

  final Future<void> Function() onRefresh;

  final ValueChanged<TransportSavedTransportationRoute> onTransportationTap;

  final ValueChanged<TransportSavedOptimizedRoute> onOptimizedTap;

  final ValueChanged<TransportSavedTransportationRoute> onDeleteTransportation;

  final ValueChanged<TransportSavedOptimizedRoute> onDeleteOptimized;

  const TransportSavedRoutesWidget({
    super.key,
    required this.controller,
    required this.onTabChanged,
    required this.onRefresh,
    required this.onTransportationTap,
    required this.onOptimizedTap,
    required this.onDeleteTransportation,
    required this.onDeleteOptimized,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: TransportModuleColors.primaryBlue,
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        children: [
          const _SavedHero(),

          const SizedBox(height: 14),

          _SavedRouteTabs(
            selected: controller.selectedTab,
            transportationCount: controller.transportationRoutes.length,
            optimizedCount: controller.optimizedRoutes.length,
            onChanged: onTabChanged,
          ),

          const SizedBox(height: 15),

          if (controller.loading)
            const Padding(
              padding: EdgeInsets.only(top: 80),
              child: Center(
                child: CircularProgressIndicator(
                  color: TransportModuleColors.brightBlue,
                ),
              ),
            )
          else if (controller.errorMessage != null)
            _ErrorState(
              message: controller.errorMessage!,
              onRetry: () {
                controller.refresh();
              },
            )
          else if (controller.isTransportationTab)
            _buildTransportationRoutes()
          else
            _buildOptimizedRoutes(),
        ],
      ),
    );
  }

  Widget _buildTransportationRoutes() {
    final List<TransportSavedTransportationRoute> routes =
        controller.transportationRoutes;

    if (routes.isEmpty) {
      return const _EmptyState(
        icon: Icons.bookmark_border_rounded,
        title: 'No Saved Routes Yet',
        subtitle:
            'Save a transportation recommendation and it will appear here.',
      );
    }

    return Column(
      children: routes.map((TransportSavedTransportationRoute route) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _TransportationSavedCard(
            route: route,
            deleting: controller.deletingId == route.id,
            onTap: () {
              onTransportationTap(route);
            },
            onDelete: () {
              onDeleteTransportation(route);
            },
          ),
        );
      }).toList(),
    );
  }

  Widget _buildOptimizedRoutes() {
    final List<TransportSavedOptimizedRoute> routes =
        controller.optimizedRoutes;

    if (routes.isEmpty) {
      return const _EmptyState(
        icon: Icons.route_outlined,
        title: 'No Optimized Routes Yet',
        subtitle: 'Save a multi-destination route and it will appear here.',
      );
    }

    return Column(
      children: routes.map((TransportSavedOptimizedRoute route) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _OptimizedSavedCard(
            route: route,
            deleting: controller.deletingId == route.id,
            onTap: () {
              onOptimizedTap(route);
            },
            onDelete: () {
              onDeleteOptimized(route);
            },
          ),
        );
      }).toList(),
    );
  }
}

class _SavedHero extends StatelessWidget {
  const _SavedHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 108,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEAF4FF), Color(0xFFF7FBFF)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFDCEBFB)),
      ),
      child: Stack(
        children: [
          const Positioned(
            left: 17,
            top: 18,
            right: 115,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your journeys,\ncloser always',
                  style: TextStyle(
                    color: TransportModuleColors.primaryBlue,
                    fontSize: 18,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Quick access to the routes you want to keep.',
                  maxLines: 2,
                  style: TextStyle(
                    color: Color(0xFF718096),
                    fontSize: 9.8,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

          Positioned(
            right: -2,
            bottom: -13,
            child: IgnorePointer(
              child: SizedBox(
                width: 118,
                height: 118,
                child: Image.asset(
                  'assets/images/transport/transporttiger.png',
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SavedRouteTabs extends StatelessWidget {
  final TransportSavedRouteTab selected;

  final int transportationCount;
  final int optimizedCount;

  final ValueChanged<TransportSavedRouteTab> onChanged;

  const _SavedRouteTabs({
    required this.selected,
    required this.transportationCount,
    required this.optimizedCount,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 52,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF0F8),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _TabButton(
              icon: Icons.directions_bus_rounded,
              label: 'Transportations',
              count: transportationCount,
              selected: selected == TransportSavedRouteTab.transportations,
              onTap: () {
                onChanged(TransportSavedRouteTab.transportations);
              },
            ),
          ),

          const SizedBox(width: 4),

          Expanded(
            child: _TabButton(
              icon: Icons.route_rounded,
              label: 'Optimized Routes',
              count: optimizedCount,
              selected: selected == TransportSavedRouteTab.optimizedRoutes,
              onTap: () {
                onChanged(TransportSavedRouteTab.optimizedRoutes);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  final IconData icon;
  final String label;

  final int count;

  final bool selected;

  final VoidCallback onTap;

  const _TabButton({
    required this.icon,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? TransportModuleColors.brightBlue : Colors.transparent,
      borderRadius: BorderRadius.circular(13),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: SizedBox.expand(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  color: selected ? Colors.white : const Color(0xFF64758A),
                  size: 16,
                ),

                const SizedBox(width: 6),

                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? Colors.white : const Color(0xFF53657A),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),

                if (count > 0) ...[
                  const SizedBox(width: 6),

                  Text(
                    '$count',
                    style: TextStyle(
                      color: selected
                          ? Colors.white
                          : TransportModuleColors.primaryBlue,
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TransportationSavedCard extends StatelessWidget {
  final TransportSavedTransportationRoute route;

  final bool deleting;

  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _TransportationSavedCard({
    required this.route,
    required this.deleting,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final Color accent = _transportColour(route);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: deleting ? null : onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(13, 13, 8, 13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2EAF4)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0C000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.13),
                  shape: BoxShape.circle,
                ),
                child: Icon(_transportIcon(route), color: accent, size: 24),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      route.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF172B4D),
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),

                    const SizedBox(height: 3),

                    Text(
                      route.modeLabel,
                      style: TextStyle(
                        color: accent,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 9),

                    _MetricsRow(
                      duration: route.formattedDuration,
                      cost: route.formattedCost,
                      distance: route.formattedDistance,
                    ),

                    const SizedBox(height: 9),

                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 13,
                          color: Color(0xFF8D9AAC),
                        ),

                        const SizedBox(width: 5),

                        Text(
                          'Saved on ${route.formattedSavedDate}',
                          style: const TextStyle(
                            color: Color(0xFF8D9AAC),
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              deleting
                  ? const Padding(
                      padding: EdgeInsets.all(10),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : Column(
                      children: [
                        PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.more_vert_rounded,
                            color: Color(0xFF7D8B9E),
                            size: 21,
                          ),
                          onSelected: (String value) {
                            if (value == 'delete') {
                              onDelete();
                            }
                          },
                          itemBuilder: (BuildContext context) {
                            return const [
                              PopupMenuItem<String>(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.delete_outline_rounded,
                                      color: Color(0xFFE23B4D),
                                      size: 19,
                                    ),
                                    SizedBox(width: 8),
                                    Text('Remove'),
                                  ],
                                ),
                              ),
                            ];
                          },
                        ),

                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFF9AA8BA),
                          size: 20,
                        ),
                      ],
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptimizedSavedCard extends StatelessWidget {
  final TransportSavedOptimizedRoute route;

  final bool deleting;

  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _OptimizedSavedCard({
    required this.route,
    required this.deleting,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    const Color accent = Color(0xFF8854D0);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: deleting ? null : onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(13, 13, 8, 13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2EAF4)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0C000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.13),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.route_rounded, color: accent, size: 24),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      route.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF172B4D),
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),

                    const SizedBox(height: 3),

                    Text(
                      route.routeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: accent,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      route.sequenceLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF718096),
                        fontSize: 8.8,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 9),

                    _MetricsRow(
                      duration: route.formattedDuration,
                      cost: route.formattedCost,
                      distance: route.formattedDistance,
                    ),

                    const SizedBox(height: 9),

                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 13,
                          color: Color(0xFF8D9AAC),
                        ),

                        const SizedBox(width: 5),

                        Text(
                          'Saved on ${route.formattedSavedDate}',
                          style: const TextStyle(
                            color: Color(0xFF8D9AAC),
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              deleting
                  ? const Padding(
                      padding: EdgeInsets.all(10),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : Column(
                      children: [
                        PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.more_vert_rounded,
                            color: Color(0xFF7D8B9E),
                            size: 21,
                          ),
                          onSelected: (String value) {
                            if (value == 'delete') {
                              onDelete();
                            }
                          },
                          itemBuilder: (BuildContext context) {
                            return const [
                              PopupMenuItem<String>(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.delete_outline_rounded,
                                      color: Color(0xFFE23B4D),
                                      size: 19,
                                    ),
                                    SizedBox(width: 8),
                                    Text('Remove'),
                                  ],
                                ),
                              ),
                            ];
                          },
                        ),

                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFF9AA8BA),
                          size: 20,
                        ),
                      ],
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricsRow extends StatelessWidget {
  final String duration;
  final String cost;
  final String distance;

  const _MetricsRow({
    required this.duration,
    required this.cost,
    required this.distance,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Metric(icon: Icons.schedule_rounded, value: duration),

        const _Dot(),

        _Metric(icon: Icons.payments_outlined, value: cost),

        const _Dot(),

        Expanded(
          child: _Metric(icon: Icons.location_on_outlined, value: distance),
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  final IconData icon;
  final String value;

  const _Metric({required this.icon, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF66778A)),

        const SizedBox(width: 4),

        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF5F7085),
            fontSize: 9.2,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 6),
      child: Text(
        '·',
        style: TextStyle(color: Color(0xFFA3AEBA), fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;

  final String title;
  final String subtitle;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 70),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: const BoxDecoration(
              color: Color(0xFFEAF3FF),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: TransportModuleColors.primaryBlue,
              size: 32,
            ),
          ),

          const SizedBox(height: 14),

          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF172B4D),
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 6),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF8492A5),
                fontSize: 10.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;

  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 65),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Color(0xFFE23B4D),
            size: 38,
          ),

          const SizedBox(height: 10),

          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF718096), fontSize: 11),
          ),

          const SizedBox(height: 12),

          TextButton(onPressed: onRetry, child: const Text('Try Again')),
        ],
      ),
    );
  }
}

Color _transportColour(TransportSavedTransportationRoute route) {
  final String summary = route.routeSummary.toLowerCase();

  if (route.transportMode == 'walking') {
    return const Color(0xFFFF9800);
  }

  if (route.transportMode == 'cycling') {
    return const Color(0xFF27AE60);
  }

  if (summary.contains('linkbike') &&
      (summary.contains('bus') || summary.contains('ferry'))) {
    return const Color(0xFF8854D0);
  }

  if (summary.contains('ferry') && !summary.contains('bus')) {
    return const Color(0xFF00A8C6);
  }

  return const Color(0xFF1677FF);
}

IconData _transportIcon(TransportSavedTransportationRoute route) {
  final String summary = route.routeSummary.toLowerCase();

  if (route.transportMode == 'walking') {
    return Icons.directions_walk_rounded;
  }

  if (route.transportMode == 'cycling') {
    return Icons.pedal_bike_rounded;
  }

  if (summary.contains('linkbike') &&
      (summary.contains('bus') || summary.contains('ferry'))) {
    return Icons.route_rounded;
  }

  if (summary.contains('ferry') && !summary.contains('bus')) {
    return Icons.directions_boat_rounded;
  }

  return Icons.directions_bus_rounded;
}
