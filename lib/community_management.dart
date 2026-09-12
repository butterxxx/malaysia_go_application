import 'package:flutter/material.dart';
import '../../database/database_link.dart';

class CommunityManagementMenuScreen extends StatefulWidget {
  const CommunityManagementMenuScreen({super.key});

  @override
  State<CommunityManagementMenuScreen> createState() => _CommunityManagementMenuScreenState();
}

class _CommunityManagementMenuScreenState extends State<CommunityManagementMenuScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Community Moderation', style: TextStyle(color: Color(0xFF102257), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Color(0xFF102257)),
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF30A95A),
          unselectedLabelColor: const Color(0xFF7A8499),
          indicatorColor: const Color(0xFF30A95A),
          tabs: const [
            Tab(icon: Icon(Icons.article_rounded), text: 'Posts'),
            Tab(icon: Icon(Icons.comment_rounded), text: 'Comments & Reviews'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _ModeratePostsTab(),
          _ModerateCommentsTab(),
        ],
      ),
    );
  }
}

class _ModeratePostsTab extends StatefulWidget {
  const _ModeratePostsTab();

  @override
  State<_ModeratePostsTab> createState() => _ModeratePostsTabState();
}

class _ModeratePostsTabState extends State<_ModeratePostsTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _posts = [];

  @override
  void initState() {
    super.initState();
    _fetchPosts();
  }

  Future<void> _fetchPosts() async {
    setState(() => _loading = true);
    try {
      final res = await DatabaseLink.client.from('posts').select('*, profiles(full_name, email)').order('created_at', ascending: false);
      setState(() {
        _posts = List<Map<String, dynamic>>.from(res);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _updatePostStatus(String postId, String status) async {
    await DatabaseLink.client.from('posts').update({'status': status}).eq('id', postId);
    _fetchPosts();
  }

  Future<void> _deletePost(String postId) async {
    await DatabaseLink.client.from('posts').delete().eq('id', postId);
    _fetchPosts();
  }

  @override
  Widget build(BuildContext context) {
    return _loading
        ? const Center(child: CircularProgressIndicator())
        : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _posts.length,
            itemBuilder: (ctx, i) {
              final post = _posts[i];
              final profile = post['profiles'] as Map<String, dynamic>?;
              final authorName = profile?['full_name'] ?? 'Unknown User';

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(authorName, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF102257))),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: post['status'] == 'approved' ? Colors.green.shade100 : Colors.amber.shade100,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              (post['status'] ?? 'pending').toString().toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: post['status'] == 'approved' ? Colors.green.shade800 : Colors.amber.shade900,
                              ),
                            ),
                          )
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(post['content'] ?? '', style: const TextStyle(fontSize: 14)),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            icon: const Icon(Icons.check_circle_outline, color: Colors.green),
                            label: const Text('Approve', style: TextStyle(color: Colors.green)),
                            onPressed: () => _updatePostStatus(post['id'], 'approved'),
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.block, color: Colors.orange),
                            label: const Text('Flag', style: TextStyle(color: Colors.orange)),
                            onPressed: () => _updatePostStatus(post['id'], 'flagged'),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: () => _deletePost(post['id']),
                          ),
                        ],
                      )
                    ],
                  ),
                ),
              );
            },
          );
  }
}

class _ModerateCommentsTab extends StatefulWidget {
  const _ModerateCommentsTab();

  @override
  State<_ModerateCommentsTab> createState() => _ModerateCommentsTabState();
}

class _ModerateCommentsTabState extends State<_ModerateCommentsTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _comments = [];

  @override
  void initState() {
    super.initState();
    _fetchComments();
  }

  Future<void> _fetchComments() async {
    setState(() => _loading = true);
    try {
      final res = await DatabaseLink.client.from('comments').select('*, profiles(full_name)').order('created_at', ascending: false);
      setState(() {
        _comments = List<Map<String, dynamic>>.from(res);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _deleteComment(String commentId) async {
    await DatabaseLink.client.from('comments').delete().eq('id', commentId);
    _fetchComments();
  }

  @override
  Widget build(BuildContext context) {
    return _loading
        ? const Center(child: CircularProgressIndicator())
        : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _comments.length,
            itemBuilder: (ctx, i) {
              final c = _comments[i];
              final profile = c['profiles'] as Map<String, dynamic>?;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  title: Text(profile?['full_name'] ?? 'Anonymous', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  subtitle: Text(c['content'] ?? '', style: const TextStyle(fontSize: 14)),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_forever, color: Colors.red),
                    onPressed: () => _deleteComment(c['id']),
                  ),
                ),
              );
            },
          );
  }
}