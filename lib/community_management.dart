import 'package:flutter/material.dart';
import 'database/database_link.dart';

/// Admin screen for reviewing community posts.
///
/// Manual moderation only — admin can view every post and remove
/// anything inappropriate. No automated/AI flagging.
class CommunityManagementMenuScreen extends StatefulWidget {
  const CommunityManagementMenuScreen({super.key});

  @override
  State<CommunityManagementMenuScreen> createState() =>
      _CommunityManagementMenuScreenState();
}

class _CommunityManagementMenuScreenState
    extends State<CommunityManagementMenuScreen> {
  static const Color deepBlue = Color(0xFF064A86);
  static const Color navy = Color(0xFF102257);
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color greyText = Color(0xFF7A8499);
  static const Color danger = Color(0xFFD64545);

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _posts = [];
  String _searchQuery = '';

  final Set<String> _busyPostIds = {};

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  // =========================================================
  // DATA LOADING
  // =========================================================

  Future<void> _loadPosts() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final rows = await DatabaseLink.client
          .from('posts')
          .select(
        'id, content, visibility, status, created_at, location_name, '
            'profiles!post_user_id_fkey(id, full_name, email, avatar_url), '
            'post_media(media_url, media_type)',
      )
          .order('created_at', ascending: false);

      final posts = List<Map<String, dynamic>>.from(rows as List);

      if (!mounted) return;

      setState(() {
        _posts = posts;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load posts: $e';
        _loading = false;
      });
    }
  }

  // =========================================================
  // ACTIONS
  // =========================================================
  Future<void> _deletePost(Map<String, dynamic> post) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Remove this post?'),
          content: const Text(
            'This permanently deletes the post for all users. '
                'This cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: danger,
                foregroundColor: Colors.white,
              ),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    final id = post['id']?.toString();

    if (id == null || id.isEmpty) {
      _showSnack('Invalid post ID');
      return;
    }

    setState(() => _busyPostIds.add(id));

    try {
      // Delete likes
      final deletedLikes = await DatabaseLink.client
          .from('post_likes')
          .delete()
          .eq('post_id', id)
          .select('id');

      debugPrint(
        'Deleted ${deletedLikes.length} likes for post $id',
      );

      // Delete comments
      final deletedComments = await DatabaseLink.client
          .from('comments')
          .delete()
          .eq('post_id', id)
          .select('id');

      debugPrint(
        'Deleted ${deletedComments.length} comments for post $id',
      );

      // Delete media
      final deletedMedia = await DatabaseLink.client
          .from('post_media')
          .delete()
          .eq('post_id', id)
          .select('id');

      debugPrint(
        'Deleted ${deletedMedia.length} media records for post $id',
      );

      // Delete the actual post
      await DatabaseLink.client
          .from('posts')
          .delete()
          .eq('id', id);

      debugPrint('Deleted post $id');

      if (!mounted) return;

      setState(() {
        _posts.removeWhere(
              (p) => p['id']?.toString() == id,
        );
        _busyPostIds.remove(id);
      });

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.green,
            content: Text('Post removed successfully'),
          ),
        );
    } catch (e) {
      debugPrint('DELETE POST ERROR: $e');

      if (!mounted) return;

      setState(() => _busyPostIds.remove(id));

      _showSnack('Failed to remove post: $e');
    }
  }
  void _showSnack(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(message),
        ),
      );
  }
  // =========================================================
  // UI
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final filteredPosts = _posts.where((p) {
      final content = (p['content'] ?? '').toString().toLowerCase();
      final profile = p['profiles'] as Map<String, dynamic>?;
      final authorName = (profile?['full_name'] ?? '').toString().toLowerCase();
      final query = _searchQuery.toLowerCase();
      return content.contains(query) || authorName.contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: navy,
        title: const Text(
          'Community Management',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search posts by content or author...',
                prefixIcon: const Icon(Icons.search_rounded, color: greyText),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFFE7EBF1)),
                ),
              ),
              onChanged: (value) => setState(() => _searchQuery = value),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? _buildErrorState()
                : _buildPostList(filteredPosts),
          ),
        ],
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
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: greyText)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _loadPosts, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }

  Widget _buildPostList(List<Map<String, dynamic>> posts) {
    if (posts.isEmpty) {
      return const Center(
        child: Text('No posts found.', style: TextStyle(color: greyText)),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadPosts,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        itemCount: posts.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _buildPostCard(posts[index]),
      ),
    );
  }

  Widget _buildPostCard(Map<String, dynamic> post) {
    final id = post['id'] as String;
    final profile = post['profiles'] as Map<String, dynamic>?;
    final authorName = (profile?['full_name'] as String?)?.trim();
    final media = List<Map<String, dynamic>>.from(post['post_media'] ?? []);
    final locationName = post['location_name'] as String?;
    final isBusy = _busyPostIds.contains(id);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7EBF1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildAvatar(profile?['avatar_url'] as String?),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (authorName?.isNotEmpty == true) ? authorName! : 'Unknown user',
                      style: const TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    Text(
                      _formatTimestamp(post['created_at'] as String?),
                      style: const TextStyle(color: greyText, fontSize: 11),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove post',
                onPressed: isBusy ? null : () => _deletePost(post),
                icon: isBusy
                    ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: danger),
                )
                    : const Icon(Icons.delete_outline_rounded, color: danger, size: 20),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Text(
            (post['content'] as String?) ?? '',
            style: const TextStyle(color: navy, fontSize: 13.5, height: 1.4),
          ),

          if (locationName != null && locationName.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.location_on_rounded, color: primaryBlue, size: 14),
                const SizedBox(width: 4),
                Text(locationName, style: const TextStyle(color: primaryBlue, fontSize: 11.5)),
              ],
            ),
          ],

          if (media.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 80,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: media.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final url = media[i]['media_url'] as String?;
                  if (url == null || url.isEmpty) return const SizedBox.shrink();
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      url,
                      width: 80,
                      height: 80,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        width: 80,
                        height: 80,
                        color: const Color(0xFFEAF3FF),
                        child: const Icon(Icons.broken_image_rounded, color: greyText, size: 20),
                      ),
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return Container(
                          width: 80,
                          height: 80,
                          color: const Color(0xFFEAF3FF),
                          child: const Center(
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAvatar(String? avatarUrl) {
    final hasUrl = avatarUrl != null && avatarUrl.isNotEmpty;

    if (!hasUrl) {
      return const CircleAvatar(
        radius: 18,
        backgroundColor: Color(0xFFEAF3FF),
        child: Icon(Icons.person_rounded, color: deepBlue, size: 18),
      );
    }

    return ClipOval(
      child: Image.network(
        avatarUrl,
        width: 36,
        height: 36,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const CircleAvatar(
          radius: 18,
          backgroundColor: Color(0xFFEAF3FF),
          child: Icon(Icons.person_rounded, color: deepBlue, size: 18),
        ),
      ),
    );
  }

  String _formatTimestamp(String? iso) {
    if (iso == null) return '';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return '';
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}