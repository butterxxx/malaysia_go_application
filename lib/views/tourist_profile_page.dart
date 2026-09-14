import 'package:flutter/material.dart';

import '../controllers/friends_controller.dart';
import '../models/friends_model.dart';
import 'friend_tourism_activity_detail_page.dart';

class TouristProfilePage extends StatefulWidget {
  final String userId;

  const TouristProfilePage({super.key, required this.userId});

  @override
  State<TouristProfilePage> createState() => _TouristProfilePageState();
}

class _TouristProfilePageState extends State<TouristProfilePage> {
  final FriendsController controller = FriendsController();

  static const Color navy = Color(0xFF102257);
  static const Color deepBlue = Color(0xFF064A86);
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color grey = Color(0xFF75809D);

  late Future<FriendUser> profileFuture;
  Future<List<FriendTourismActivity>>? activitiesFuture;

  bool loadingAction = false;
  bool isFriend = false;
  bool relationshipLoading = true;
  String? requestStatus;

  @override
  void initState() {
    super.initState();
    profileFuture = controller.getTouristById(widget.userId);
    _loadRelationship();
  }

  Future<void> _loadRelationship() async {
    final friend = await controller.isFriend(widget.userId);
    final status = await controller.getFriendRequestStatus(widget.userId);
    if (!mounted) return;

    setState(() {
      isFriend = friend;
      requestStatus = status;
      relationshipLoading = false;
      activitiesFuture = friend
          ? controller.getFriendRecentTourismActivities(widget.userId, limit: 6)
          : null;
    });
  }

  Future<void> _refreshActivities() async {
    if (!isFriend) return;
    setState(() {
      activitiesFuture = controller.getFriendRecentTourismActivities(widget.userId, limit: 6);
    });
    await activitiesFuture;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFD),
      body: SafeArea(
        child: FutureBuilder<FriendUser>(
          future: profileFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: primaryBlue));
            }
            if (snapshot.hasError || !snapshot.hasData) return _errorState();

            final tourist = snapshot.data!;
            return RefreshIndicator(
              color: primaryBlue,
              onRefresh: () async {
                profileFuture = controller.getTouristById(widget.userId);
                await _loadRelationship();
                await _refreshActivities();
                if (mounted) setState(() {});
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                children: [
                  _header(),
                  const SizedBox(height: 22),
                  _profileHeader(tourist),
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: _relationshipButton(tourist),
                  ),
                  if (!relationshipLoading && isFriend) ...[
                    const SizedBox(height: 28),
                    _recentActivitiesSection(),
                  ],
                  const SizedBox(height: 32),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _profileHeader(FriendUser tourist) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          CircleAvatar(
            radius: 58,
            backgroundColor: const Color(0xFFEAF3FF),
            backgroundImage: tourist.avatarUrl != null && tourist.avatarUrl!.isNotEmpty
                ? NetworkImage(tourist.avatarUrl!)
                : const AssetImage('assets/images/glossy_tiger_explorer_mascot.png') as ImageProvider,
          ),
          const SizedBox(height: 15),
          Text(tourist.fullName,
              textAlign: TextAlign.center,
              style: const TextStyle(color: navy, fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 7),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.location_on_outlined, size: 17, color: grey),
              const SizedBox(width: 4),
              Flexible(child: Text(tourist.location,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: grey, fontSize: 11))),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11),
            child: Text(tourist.preference,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF687590), fontSize: 11, height: 1.45)),
          ),
        ],
      ),
    );
  }

  Widget _recentActivitiesSection() {
    final future = activitiesFuture;
    if (future == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: const Color(0xFFE9F3FF), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.explore_rounded, color: primaryBlue, size: 21),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Recent Tourism Activities',
                        style: TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w800)),
                    SizedBox(height: 2),
                    Text('Activities shared since you became friends',
                        style: TextStyle(color: grey, fontSize: 10.5, height: 1.3)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FutureBuilder<List<FriendTourismActivity>>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return _activitiesLoading();
              if (snapshot.hasError) return _activitiesError();
              final activities = snapshot.data ?? const <FriendTourismActivity>[];
              if (activities.isEmpty) return _emptyActivities();
              return Column(
                children: activities
                    .map((activity) => Padding(
                  padding: const EdgeInsets.only(bottom: 11),
                  child: _activityCard(activity),
                ))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _activityCard(FriendTourismActivity activity) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => FriendTourismActivityDetailPage(activity: activity)),
        ),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE7EBF3)),
          ),
          child: Row(
            children: [
              _activityThumbnail(activity),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(activity.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: navy, fontSize: 13, height: 1.25, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 5),
                    Text(activity.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: grey, fontSize: 10.5, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 6),
                    Text(_relativeTime(activity.occurredAt),
                        style: TextStyle(color: _activityColor(activity.type), fontSize: 10, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF8390A9), size: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _activityThumbnail(FriendTourismActivity activity) {
    final image = activity.imageUrl?.trim() ?? '';
    if (_isHttpUrl(image)) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.network(image, width: 62, height: 62, fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _activityIconBox(activity.type)),
      );
    }
    return _activityIconBox(activity.type);
  }

  Widget _activityIconBox(FriendTourismActivityType type) {
    return Container(
      width: 62,
      height: 62,
      decoration: BoxDecoration(
        color: _activityColor(type).withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(14),
      ),
      alignment: Alignment.center,
      child: Icon(_activityIcon(type), size: 29, color: _activityColor(type)),
    );
  }

  Widget _activitiesLoading() => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(vertical: 28),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE7EBF3))),
    child: const Center(child: CircularProgressIndicator(color: primaryBlue, strokeWidth: 2.5)),
  );

  Widget _emptyActivities() => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(20, 26, 20, 26),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE7EBF3))),
    child: const Column(
      children: [
        Icon(Icons.travel_explore_rounded, size: 42, color: Color(0xFFB5C2D4)),
        SizedBox(height: 10),
        Text('No recent tourism activities yet.', textAlign: TextAlign.center,
            style: TextStyle(color: navy, fontSize: 13, fontWeight: FontWeight.w700)),
        SizedBox(height: 5),
        Text('New trip check-ins, event attendance and NFC discoveries will appear here after you become friends.',
            textAlign: TextAlign.center, style: TextStyle(color: grey, fontSize: 10.5, height: 1.45)),
      ],
    ),
  );

  Widget _activitiesError() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFFFD9D9))),
    child: Column(
      children: [
        const Icon(Icons.error_outline_rounded, color: Color(0xFFE35A5A)),
        const SizedBox(height: 7),
        const Text('Unable to load recent activities.', style: TextStyle(color: navy, fontSize: 12, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        TextButton(onPressed: _refreshActivities, child: const Text('Try Again')),
      ],
    ),
  );

  Widget _relationshipButton(FriendUser tourist) {
    if (relationshipLoading || loadingAction) {
      return const Center(child: CircularProgressIndicator(color: primaryBlue));
    }
    if (isFriend) {
      return OutlinedButton.icon(
        onPressed: null,
        icon: const Icon(Icons.people_alt_rounded),
        label: const Text('Friends'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 52)),
      );
    }
    if (requestStatus == 'sent') {
      return OutlinedButton.icon(
        onPressed: null,
        icon: const Icon(Icons.schedule_rounded),
        label: const Text('Request Sent'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 52)),
      );
    }
    if (requestStatus == 'received') {
      return OutlinedButton.icon(
        onPressed: null,
        icon: const Icon(Icons.mark_email_unread_outlined),
        label: const Text('Request Received'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 52)),
      );
    }
    return ElevatedButton.icon(
      onPressed: () async {
        setState(() => loadingAction = true);
        try {
          await controller.sendFriendRequest(tourist.userId);
          await _loadRelationship();
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
          );
        } finally {
          if (mounted) setState(() => loadingAction = false);
        }
      },
      icon: const Icon(Icons.person_add_alt_1_rounded),
      label: const Text('Add Friend'),
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(double.infinity, 52),
        backgroundColor: primaryBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.07), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: IconButton(
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.arrow_back_rounded, color: deepBlue),
            ),
          ),
          const Expanded(
            child: Text('Tourist Profile', textAlign: TextAlign.center,
                style: TextStyle(color: navy, fontSize: 21, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 46),
        ],
      ),
    );
  }

  Widget _errorState() => Column(
    children: [
      _header(),
      const Expanded(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(30),
            child: Text('Unable to load this tourist profile.', textAlign: TextAlign.center,
                style: TextStyle(color: grey, fontSize: 13)),
          ),
        ),
      ),
    ],
  );

  IconData _activityIcon(FriendTourismActivityType type) {
    switch (type) {
      case FriendTourismActivityType.tripCheckIn:
        return Icons.location_on_rounded;
      case FriendTourismActivityType.eventAttendance:
        return Icons.celebration_rounded;
      case FriendTourismActivityType.nfcDiscovery:
        return Icons.contactless_rounded;
    }
  }

  Color _activityColor(FriendTourismActivityType type) {
    switch (type) {
      case FriendTourismActivityType.tripCheckIn:
        return const Color(0xFF2E7CF6);
      case FriendTourismActivityType.eventAttendance:
        return const Color(0xFFFF8A34);
      case FriendTourismActivityType.nfcDiscovery:
        return const Color(0xFF6C55E8);
    }
  }

  String _relativeTime(DateTime value) {
    final difference = DateTime.now().difference(value.toLocal());
    if (difference.isNegative || difference.inMinutes < 1) return 'Just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes} min${difference.inMinutes == 1 ? '' : 's'} ago';
    if (difference.inHours < 24) return '${difference.inHours} hour${difference.inHours == 1 ? '' : 's'} ago';
    if (difference.inDays < 7) return '${difference.inDays} day${difference.inDays == 1 ? '' : 's'} ago';
    final local = value.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  bool _isHttpUrl(String value) => value.startsWith('http://') || value.startsWith('https://');
}