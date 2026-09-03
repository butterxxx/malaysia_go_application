import 'package:flutter/material.dart';
import 'tourism_trail.dart';
import 'rewards_management.dart';
import 'redemption_reward.dart';

/// =====================================================================
/// Malaysia Go — Administrative Module
/// Admin Dashboard Page
///
/// Covers the 3 admin areas from the project spec:
///   1. Tourism Content Management
///   2. Rewards and Engagement Management
///   3. User & Community Management
///
/// Colors are pulled from Theme.of(context).colorScheme, so this
/// automatically matches your app's seed color (0xFF064A86) — no
/// hardcoded palette to maintain.
///
/// Drop this file into lib/views/admin_dashboard_page.dart
/// =====================================================================

// ---------------------------------------------------------------------
// Data model for a single admin action tile.
// `color` is optional — when null, the card falls back to the theme's
// primary color at build time.
// ---------------------------------------------------------------------
class AdminAction {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color? color;
  final VoidCallback onTap;

  const AdminAction({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.color,
  });
}

// ---------------------------------------------------------------------
// Data model for a section (e.g. "Tourism Content Management")
// ---------------------------------------------------------------------
class AdminSection {
  final String title;
  final IconData icon;
  final List<AdminAction> actions;

  const AdminSection({
    required this.title,
    required this.icon,
    required this.actions,
  });
}

// ---------------------------------------------------------------------
// Main Admin Dashboard Page
// ---------------------------------------------------------------------
class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key});

  List<AdminSection> _buildSections(BuildContext context) {
    return [
      AdminSection(
        title: 'Tourism Content Management',
        icon: Icons.map_outlined,
        actions: [
          AdminAction(
            title: 'Manage Attractions',
            subtitle: 'Add, edit, or remove tourist attractions',
            icon: Icons.place_outlined,
            onTap: () => _goTo(context, 'Manage Attractions'),
          ),
          AdminAction(
            title: 'Manage Heritage Content',
            subtitle: 'AR heritage stories, timelines & media',
            icon: Icons.account_balance_outlined,
            onTap: () => _goTo(context, 'Manage Heritage Content'),
          ),
          AdminAction(
            title: 'Manage Cultural Events',
            subtitle: 'Festivals, workshops & event schedules',
            icon: Icons.festival_outlined,
            onTap: () => _goTo(context, 'Manage Cultural Events'),
          ),
          AdminAction(
            title: 'Manage Tourism Trails',
            subtitle: 'Heritage, food, nature & street-art trails',
            icon: Icons.route_outlined,
            onTap: () => _goTo(context, 'Manage Tourism Trails'),
          ),
        ],
      ),
      AdminSection(
        title: 'Rewards & Engagement Management',
        icon: Icons.emoji_events_outlined,
        actions: [
          AdminAction(
            title: 'Manage XP Rules',
            subtitle: 'Configure XP earned per activity',
            icon: Icons.bolt_outlined,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const XpRulesManagementPage())),
          ),
          AdminAction(
            title: 'Manage Badges',
            subtitle: 'Create & edit achievement badges',
            icon: Icons.military_tech_outlined,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const BadgesManagementPage())),
          ),
          AdminAction(
            title: 'Manage Achievements',
            subtitle: 'Set milestones & unlock conditions',
            icon: Icons.flag_outlined,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const AchievementsManagementPage())),
          ),
          AdminAction(
            title: 'Manage Vouchers',
            subtitle: 'Create promo vouchers for local businesses',
            icon: Icons.confirmation_number_outlined,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const VouchersManagementPage())),
          ),
          AdminAction(
            title: 'Manage Reward Redemption',
            subtitle: 'Approve & track redemption requests',
            icon: Icons.redeem_outlined,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const RewardRedemptionPage())),
          ),
        ],
      ),
      AdminSection(
        title: 'User & Community Management',
        icon: Icons.groups_outlined,
        actions: [
          AdminAction(
            title: 'Manage User Accounts',
            subtitle: 'View, edit & search user profiles',
            icon: Icons.manage_accounts_outlined,
            onTap: () => _goTo(context, 'Manage User Accounts'),
          ),
          AdminAction(
            title: 'Suspend / Delete Users',
            subtitle: 'Take action on flagged accounts',
            icon: Icons.person_off_outlined,
            color: Theme.of(context).colorScheme.error,
            onTap: () => _goTo(context, 'Suspend / Delete Users'),
          ),
          AdminAction(
            title: 'View User Travel History',
            subtitle: 'Check-ins, trails & itineraries completed',
            icon: Icons.history_outlined,
            onTap: () => _goTo(context, 'View User Travel History'),
          ),
          AdminAction(
            title: 'Moderate Posts & Comments',
            subtitle: 'Review flagged community content',
            icon: Icons.forum_outlined,
            onTap: () => _goTo(context, 'Moderate Posts & Comments'),
          ),
          AdminAction(
            title: 'Moderate Reviews',
            subtitle: 'Review flagged attraction/business reviews',
            icon: Icons.rate_review_outlined,
            onTap: () => _goTo(context, 'Moderate Reviews'),
          ),
        ],
      ),
    ];
  }

  void _goTo(BuildContext context, String label) {
    Widget destination;

    if (label == 'Manage Tourism Trails') {
      destination = const TourismTrailTrackingPage();
    } else {
      destination = AdminPlaceholderPage(title: label);
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => destination),
    );
  }


  @override
  Widget build(BuildContext context) {
    final sections = _buildSections(context);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 0,
        title: const Text(
          'Admin Dashboard',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          const _OverviewStatsRow(),
          const SizedBox(height: 24),
          for (final section in sections) ...[
            _SectionHeader(title: section.title, icon: section.icon),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: section.actions.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.95,
              ),
              itemBuilder: (context, index) {
                return _AdminActionCard(action: section.actions[index]);
              },
            ),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Quick stats row (wire these up to your Supabase counts)
// ---------------------------------------------------------------------
class _OverviewStatsRow extends StatelessWidget {
  const _OverviewStatsRow();

  @override
  Widget build(BuildContext context) {
    final stats = const [
      _StatItem(label: 'Attractions', value: '128', icon: Icons.place),
      _StatItem(label: 'Active Users', value: '3.4K', icon: Icons.people),
      _StatItem(label: 'Flagged Items', value: '7', icon: Icons.flag),
    ];
    return Row(
      children: [
        for (int i = 0; i < stats.length; i++) ...[
          Expanded(child: stats[i]),
          if (i != stats.length - 1) const SizedBox(width: 10),
        ],
      ],
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _StatItem({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: scheme.primary, size: 20),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Section header ("Tourism Content Management" etc.)
// ---------------------------------------------------------------------
class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const _SectionHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: scheme.secondary),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------
// Single admin action card
// ---------------------------------------------------------------------
class _AdminActionCard extends StatelessWidget {
  final AdminAction action;

  const _AdminActionCard({required this.action});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tint = action.color ?? scheme.primary;

    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: action.onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: tint.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(action.icon, color: tint, size: 20),
              ),
              const Spacer(),
              Text(
                action.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                action.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Placeholder destination page — replace with the real CRUD screen
// for each action (e.g. ManageAttractionsPage, ManageBadgesPage...)
// ---------------------------------------------------------------------
class AdminPlaceholderPage extends StatelessWidget {
  final String title;
  const AdminPlaceholderPage({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        title: Text(title),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.construction_outlined,
                  size: 48, color: scheme.onSurfaceVariant.withOpacity(0.5)),
              const SizedBox(height: 12),
              Text(
                '$title screen goes here.\nHook this up to your Supabase table.',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}