import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../database/database_link.dart';

const Color deepBlue = Color(0xFF064A86);
const Color navy = Color(0xFF102257);
const Color primaryBlue = Color(0xFF2E7CF6);
const Color yellow = Color(0xFFFFB51B);

class ManageTourismTrailsTab extends StatefulWidget {
  const ManageTourismTrailsTab({super.key});

  @override
  State<ManageTourismTrailsTab> createState() =>
      _ManageTourismTrailsTabState();
}

class _ManageTourismTrailsTabState
    extends State<ManageTourismTrailsTab> {
  final SupabaseClient _supabase = DatabaseLink.client;

  final TextEditingController _searchController =
  TextEditingController();

  List<Map<String, dynamic>> _trails = [];
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();

    _loadTrails();

    _searchController.addListener(() {
      setState(() {
        _searchQuery =
            _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ============================================================
  // LOAD TOURISM TRAILS
  // ============================================================

  Future<void> _loadTrails() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await _supabase
          .from('tourism_trails')
          .select('''
            id,
            title,
            description,
            created_by,
            is_active,
            created_at,
            updated_at
          ''')
          .order('created_at', ascending: false);

      final List<Map<String, dynamic>> loadedTrails = [];

      for (final rawTrail in response) {
        final trail = Map<String, dynamic>.from(rawTrail);

        final String trailId =
        trail['id'].toString();

        final linkedResponse = await _supabase
            .from('tourism_trail_events')
            .select('''
              id,
              tourism_trail_id,
              event_id,
              display_order,
              created_at,
              events (
                id,
                title,
                description,
                location,
                start_date,
                end_date,
                image_url,
                is_active
              )
            ''')
            .eq('tourism_trail_id', trailId)
            .order('display_order', ascending: true);

        final List<Map<String, dynamic>> linkedEvents = [];

        for (final rawLink in linkedResponse) {
          final link =
          Map<String, dynamic>.from(rawLink);

          final eventData = link['events'];

          if (eventData is Map) {
            linkedEvents.add({
              'link_id': link['id'],
              'event_id': link['event_id'],
              'display_order': link['display_order'],
              'event': Map<String, dynamic>.from(
                eventData,
              ),
            });
          }
        }

        trail['linked_events'] = linkedEvents;

        loadedTrails.add(trail);
      }

      if (!mounted) return;

      setState(() {
        _trails = loadedTrails;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showSnackBar(
        'Failed to load tourism trails: $e',
        isError: true,
      );
    }
  }

  // ============================================================
  // FILTER
  // ============================================================

  List<Map<String, dynamic>> get _filteredTrails {
    if (_searchQuery.isEmpty) {
      return _trails;
    }

    return _trails.where((trail) {
      final String title =
      (trail['title'] ?? '')
          .toString()
          .toLowerCase();

      final String description =
      (trail['description'] ?? '')
          .toString()
          .toLowerCase();

      final List linkedEvents =
          trail['linked_events'] as List? ?? [];

      final String eventText =
      linkedEvents.map((item) {
        final event = item['event'];

        if (event is Map) {
          return [
            event['title'],
            event['location'],
            event['description'],
          ].join(' ').toLowerCase();
        }

        return '';
      }).join(' ');

      return title.contains(_searchQuery) ||
          description.contains(_searchQuery) ||
          eventText.contains(_searchQuery);
    }).toList();
  }

  // ============================================================
  // CREATE
  // ============================================================

  Future<void> _createTrail() async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
      const _TourismTrailEditorDialog(),
    );

    if (result == true) {
      await _loadTrails();
    }
  }

  // ============================================================
  // EDIT
  // ============================================================

  Future<void> _editTrail(
      Map<String, dynamic> trail,
      ) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _TourismTrailEditorDialog(
            trail: trail,
          ),
    );

    if (result == true) {
      await _loadTrails();
    }
  }

  // ============================================================
  // VIEW
  // ============================================================

  Future<void> _viewTrail(
      Map<String, dynamic> trail,
      ) async {
    await showDialog<void>(
      context: context,
      builder: (_) =>
          _TourismTrailDetailsDialog(
            trail: trail,
          ),
    );
  }

  // ============================================================
  // TOGGLE ACTIVE
  // ============================================================

  Future<void> _toggleActive(
      Map<String, dynamic> trail,
      ) async {
    final bool currentStatus =
        trail['is_active'] == true;

    final String trailId =
    trail['id'].toString();

    try {
      await _supabase
          .from('tourism_trails')
          .update({
        'is_active': !currentStatus,
        'updated_at':
        DateTime.now().toIso8601String(),
      }).eq('id', trailId);

      if (!mounted) return;

      _showSnackBar(
        !currentStatus
            ? 'Tourism trail activated.'
            : 'Tourism trail deactivated.',
      );

      await _loadTrails();
    } catch (e) {
      if (!mounted) return;

      _showSnackBar(
        'Failed to update trail status: $e',
        isError: true,
      );
    }
  }

  // ============================================================
  // DELETE
  // ============================================================

  Future<void> _deleteTrail(
      Map<String, dynamic> trail,
      ) async {
    final String title =
    (trail['title'] ?? 'this tourism trail')
        .toString();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Delete Tourism Trail',
          ),
          content: Text(
            'Are you sure you want to delete '
                '"$title"?\n\n'
                'The linked event relationships will '
                'also be removed.',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              onPressed: () =>
                  Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      final String trailId =
      trail['id'].toString();

      await _supabase
          .from('tourism_trail_events')
          .delete()
          .eq('tourism_trail_id', trailId);

      await _supabase
          .from('tourism_trails')
          .delete()
          .eq('id', trailId);

      if (!mounted) return;

      _showSnackBar(
        'Tourism trail deleted.',
      );

      await _loadTrails();
    } catch (e) {
      if (!mounted) return;

      _showSnackBar(
        'Failed to delete tourism trail: $e',
        isError: true,
      );
    }
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isMobile =
            constraints.maxWidth < 650;

        final bool isTablet =
            constraints.maxWidth < 950;

        if (isMobile) {
          return Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tourism Trails',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight:
                        FontWeight.bold,
                        color: navy,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _createTrail,
                    icon: const Icon(
                      Icons.add,
                      size: 18,
                    ),
                    label: const Text(
                      'Create',
                    ),
                    style:
                    ElevatedButton.styleFrom(
                      backgroundColor:
                      primaryBlue,
                      foregroundColor:
                      Colors.white,
                      padding:
                      const EdgeInsets
                          .symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildSearchField(),
            ],
          );
        }

        if (isTablet) {
          return Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tourism Trails',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight:
                        FontWeight.bold,
                        color: navy,
                      ),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _createTrail,
                    icon: const Icon(
                      Icons.add,
                    ),
                    label: const Text(
                      'Create Trail',
                    ),
                    style:
                    ElevatedButton.styleFrom(
                      backgroundColor:
                      primaryBlue,
                      foregroundColor:
                      Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildSearchField(),
            ],
          );
        }

        return Row(
          children: [
            Expanded(
              child: Text(
                'Tourism Trails',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight:
                  FontWeight.bold,
                  color: navy,
                ),
              ),
            ),
            SizedBox(
              width: 280,
              child: _buildSearchField(),
            ),
            const SizedBox(width: 16),
            ElevatedButton.icon(
              onPressed: _createTrail,
              icon: const Icon(Icons.add),
              label: const Text(
                'Create Trail',
              ),
              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                primaryBlue,
                foregroundColor:
                Colors.white,
                padding:
                const EdgeInsets
                    .symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      decoration: InputDecoration(
        hintText:
        'Search tourism trails or events...',
        prefixIcon:
        const Icon(Icons.search),
        suffixIcon:
        _searchQuery.isNotEmpty
            ? IconButton(
          onPressed: () {
            _searchController.clear();
          },
          icon:
          const Icon(Icons.clear),
        )
            : null,
        filled: true,
        fillColor: Colors.white,
        border:
        OutlineInputBorder(
          borderRadius:
          BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding:
        const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
    );
  }

  // ============================================================
  // TRAIL CARD
  // ============================================================

  Widget _buildTrailCard(
      Map<String, dynamic> trail,
      ) {
    final bool isActive =
        trail['is_active'] == true;

    final String title =
    (trail['title'] ??
        'Untitled Trail')
        .toString();

    final String description =
    (trail['description'] ?? '')
        .toString();

    final List linkedEvents =
        trail['linked_events']
        as List? ??
            [];

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool compact =
            constraints.maxWidth < 600;

        return Card(
          margin:
          const EdgeInsets.only(
            bottom: 16,
          ),
          elevation: 1.5,
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(16),
          ),
          child: Padding(
            padding: EdgeInsets.all(
              compact ? 16 : 20,
            ),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Container(
                      width:
                      compact ? 44 : 52,
                      height:
                      compact ? 44 : 52,
                      decoration:
                      BoxDecoration(
                        color: deepBlue
                            .withOpacity(
                            0.1),
                        borderRadius:
                        BorderRadius
                            .circular(
                          14,
                        ),
                      ),
                      child: Icon(
                        Icons.route,
                        color: deepBlue,
                        size:
                        compact ? 24 : 28,
                      ),
                    ),
                    const SizedBox(
                      width: 12,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                        children: [
                          Text(
                            title,
                            maxLines: 2,
                            overflow:
                            TextOverflow
                                .ellipsis,
                            style: TextStyle(
                              fontSize:
                              compact
                                  ? 17
                                  : 19,
                              fontWeight:
                              FontWeight
                                  .bold,
                              color: navy,
                            ),
                          ),
                          const SizedBox(
                              height: 6),
                          Container(
                            padding:
                            const EdgeInsets
                                .symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration:
                            BoxDecoration(
                              color: isActive
                                  ? Colors
                                  .green
                                  .withOpacity(
                                  0.1)
                                  : Colors
                                  .grey
                                  .withOpacity(
                                  0.12),
                              borderRadius:
                              BorderRadius
                                  .circular(
                                20,
                              ),
                            ),
                            child: Text(
                              isActive
                                  ? 'Active'
                                  : 'Inactive',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight:
                                FontWeight
                                    .w600,
                                color: isActive
                                    ? Colors
                                    .green
                                    .shade700
                                    : Colors
                                    .grey
                                    .shade700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!compact)
                      PopupMenuButton<
                          String>(
                        onSelected:
                            (value) {
                          switch (value) {
                            case 'view':
                              _viewTrail(
                                  trail);
                              break;

                            case 'edit':
                              _editTrail(
                                  trail);
                              break;

                            case 'toggle':
                              _toggleActive(
                                  trail);
                              break;

                            case 'delete':
                              _deleteTrail(
                                  trail);
                              break;
                          }
                        },
                        itemBuilder:
                            (context) =>
                        [
                          const PopupMenuItem(
                            value: 'view',
                            child:
                            ListTile(
                              leading:
                              Icon(
                                Icons
                                    .visibility_outlined,
                              ),
                              title:
                              Text(
                                'View',
                              ),
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'edit',
                            child:
                            ListTile(
                              leading:
                              Icon(
                                Icons
                                    .edit_outlined,
                              ),
                              title:
                              Text(
                                'Edit',
                              ),
                            ),
                          ),
                          PopupMenuItem(
                            value:
                            'toggle',
                            child:
                            ListTile(
                              leading:
                              const Icon(
                                Icons
                                    .power_settings_new,
                              ),
                              title:
                              Text(
                                isActive
                                    ? 'Deactivate'
                                    : 'Activate',
                              ),
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child:
                            ListTile(
                              leading:
                              Icon(
                                Icons
                                    .delete_outline,
                                color:
                                Colors.red,
                              ),
                              title:
                              Text(
                                'Delete',
                                style:
                                TextStyle(
                                  color:
                                  Colors.red,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(
                    height: 14),
                if (description.isNotEmpty)
                  Text(
                    description,
                    maxLines: 3,
                    overflow:
                    TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize:
                      compact ? 13 : 14,
                      height: 1.45,
                      color:
                      Colors.grey.shade700,
                    ),
                  ),
                const SizedBox(
                    height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    _statItem(
                      Icons
                          .event_outlined,
                      '${linkedEvents.length} event${linkedEvents.length == 1 ? '' : 's'}',
                    ),
                    _statItem(
                      Icons.route_outlined,
                      'Tourism Trail',
                    ),
                  ],
                ),
                const SizedBox(
                    height: 16),
                if (compact)
                  Column(
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .stretch,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () =>
                            _viewTrail(
                                trail),
                        icon: const Icon(
                          Icons
                              .visibility_outlined,
                        ),
                        label:
                        const Text(
                          'View',
                        ),
                      ),
                      const SizedBox(
                          height: 8),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _editTrail(
                                trail),
                        icon: const Icon(
                          Icons
                              .edit_outlined,
                        ),
                        label:
                        const Text(
                          'Edit',
                        ),
                      ),
                      const SizedBox(
                          height: 8),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _toggleActive(
                                trail),
                        icon: const Icon(
                          Icons
                              .power_settings_new,
                        ),
                        label: Text(
                          isActive
                              ? 'Deactivate'
                              : 'Activate',
                        ),
                      ),
                      const SizedBox(
                          height: 8),
                      TextButton.icon(
                        onPressed: () =>
                            _deleteTrail(
                                trail),
                        icon: const Icon(
                          Icons
                              .delete_outline,
                          color: Colors.red,
                        ),
                        label: const Text(
                          'Delete',
                          style:
                          TextStyle(
                            color:
                            Colors.red,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () =>
                            _viewTrail(
                                trail),
                        icon: const Icon(
                          Icons
                              .visibility_outlined,
                          size: 18,
                        ),
                        label:
                        const Text(
                          'View',
                        ),
                      ),
                      const SizedBox(
                          width: 8),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _editTrail(
                                trail),
                        icon: const Icon(
                          Icons
                              .edit_outlined,
                          size: 18,
                        ),
                        label:
                        const Text(
                          'Edit',
                        ),
                      ),
                      const SizedBox(
                          width: 8),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _toggleActive(
                                trail),
                        icon: const Icon(
                          Icons
                              .power_settings_new,
                          size: 18,
                        ),
                        label: Text(
                          isActive
                              ? 'Deactivate'
                              : 'Activate',
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () =>
                            _deleteTrail(
                                trail),
                        icon: const Icon(
                          Icons
                              .delete_outline,
                          color: Colors.red,
                          size: 18,
                        ),
                        label: const Text(
                          'Delete',
                          style:
                          TextStyle(
                            color:
                            Colors.red,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statItem(
      IconData icon,
      String text,
      ) {
    return ConstrainedBox(
      constraints:
      const BoxConstraints(
        maxWidth: 220,
      ),
      child: Row(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 18,
            color: deepBlue,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              overflow:
              TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color:
                Colors.grey.shade700,
                fontWeight:
                FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // EMPTY STATE
  // ============================================================

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding:
        const EdgeInsets.symmetric(
          vertical: 70,
          horizontal: 24,
        ),
        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration:
              BoxDecoration(
                color: deepBlue
                    .withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.route_outlined,
                size: 40,
                color: deepBlue,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _searchQuery.isEmpty
                  ? 'No Tourism Trails Yet'
                  : 'No Tourism Trails Found',
              style: TextStyle(
                fontSize: 20,
                fontWeight:
                FontWeight.bold,
                color: navy,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _searchQuery.isEmpty
                  ? 'Create your first tourism trail and link it to tourism events.'
                  : 'Try a different search term.',
              textAlign:
              TextAlign.center,
              style: TextStyle(
                color:
                Colors.grey.shade600,
                height: 1.4,
              ),
            ),
            if (_searchQuery.isEmpty) ...[
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed:
                _createTrail,
                icon:
                const Icon(Icons.add),
                label: const Text(
                  'Create Tourism Trail',
                ),
                style:
                ElevatedButton.styleFrom(
                  backgroundColor:
                  primaryBlue,
                  foregroundColor:
                  Colors.white,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder:
          (context, constraints) {
        final double horizontalPadding =
        constraints.maxWidth < 600
            ? 12
            : constraints.maxWidth < 1000
            ? 20
            : 28;

        return RefreshIndicator(
          onRefresh: _loadTrails,
          child: CustomScrollView(
            physics:
            const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding:
                EdgeInsets.fromLTRB(
                  horizontalPadding,
                  20,
                  horizontalPadding,
                  0,
                ),
                sliver:
                SliverToBoxAdapter(
                  child:
                  _buildHeader(),
                ),
              ),
              SliverPadding(
                padding:
                EdgeInsets.fromLTRB(
                  horizontalPadding,
                  24,
                  horizontalPadding,
                  30,
                ),
                sliver: _isLoading
                    ? const SliverFillRemaining(
                  hasScrollBody:
                  false,
                  child: Center(
                    child:
                    CircularProgressIndicator(),
                  ),
                )
                    : _filteredTrails
                    .isEmpty
                    ? SliverFillRemaining(
                  hasScrollBody:
                  false,
                  child:
                  _buildEmptyState(),
                )
                    : SliverList(
                  delegate:
                  SliverChildBuilderDelegate(
                        (context,
                        index) {
                      return _buildTrailCard(
                        _filteredTrails[
                        index],
                      );
                    },
                    childCount:
                    _filteredTrails
                        .length,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ============================================================
  // SNACKBAR
  // ============================================================

  void _showSnackBar(
      String message, {
        bool isError = false,
      }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content:
          Text(message),
          backgroundColor:
          isError
              ? Colors.red.shade700
              : Colors.green.shade700,
          behavior:
          SnackBarBehavior.floating,
        ),
      );
  }
}

// ============================================================================
// TOURISM TRAIL EDITOR
// ============================================================================

class _TourismTrailEditorDialog
    extends StatefulWidget {
  final Map<String, dynamic>? trail;

  const _TourismTrailEditorDialog({
    this.trail,
  });

  @override
  State<_TourismTrailEditorDialog>
  createState() =>
      _TourismTrailEditorDialogState();
}

class _TourismTrailEditorDialogState
    extends State<
        _TourismTrailEditorDialog> {
  final SupabaseClient _supabase =
      DatabaseLink.client;

  final GlobalKey<FormState> _formKey =
  GlobalKey<FormState>();

  final TextEditingController
  _titleController =
  TextEditingController();

  final TextEditingController
  _descriptionController =
  TextEditingController();

  List<Map<String, dynamic>> _events =
  [];

  final Set<String>
  _selectedEventIds = {};

  bool _isActive = true;
  bool _isLoading = true;
  bool _isSaving = false;

  bool get _isEditing =>
      widget.trail != null;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  // ============================================================
  // LOAD EVENTS
  // ============================================================

  Future<void> _loadData() async {
    try {
      final response =
      await _supabase
          .from('events')
          .select('''
                id,
                title,
                description,
                location,
                start_date,
                end_date,
                image_url,
                is_active
              ''')
          .eq('is_active', true)
          .order(
        'start_date',
        ascending: true,
      );

      final List<Map<String, dynamic>>
      loadedEvents = response
          .map<Map<String, dynamic>>(
            (event) =>
        Map<String, dynamic>.from(
          event,
        ),
      )
          .toList();

      if (_isEditing) {
        final trail = widget.trail!;

        _titleController.text =
            (trail['title'] ?? '')
                .toString();

        _descriptionController.text =
            (trail['description'] ?? '')
                .toString();

        _isActive =
            trail['is_active'] == true;

        final List linkedEvents =
            trail['linked_events']
            as List? ??
                [];

        for (final item
        in linkedEvents) {
          final eventId =
          item['event_id'];

          if (eventId != null) {
            _selectedEventIds.add(
              eventId.toString(),
            );
          }
        }
      }

      if (!mounted) return;

      setState(() {
        _events = loadedEvents;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showError(
        'Failed to load events: $e',
      );
    }
  }

  // ============================================================
  // SAVE TOURISM TRAIL
  // ============================================================

  Future<void> _saveTrail() async {
    if (!_formKey.currentState!
        .validate()) {
      return;
    }

    if (_selectedEventIds.isEmpty) {
      _showError(
        'Please select at least one event for this tourism trail.',
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final user =
          _supabase.auth.currentUser;

      if (user == null) {
        throw Exception(
          'You must be logged in to manage tourism trails.',
        );
      }

      final String title =
      _titleController.text.trim();

      final String description =
      _descriptionController.text.trim();

      String trailId;

      // ========================================================
      // CREATE
      // ========================================================

      if (!_isEditing) {
        final inserted =
        await _supabase
            .from('tourism_trails')
            .insert({
          'title': title,
          'description':
          description,
          'created_by': user.id,
          'is_active': _isActive,
        })
            .select('id')
            .single();

        trailId =
            inserted['id'].toString();
      }

      // ========================================================
      // UPDATE
      // ========================================================

      else {
        trailId =
            widget.trail!['id']
                .toString();

        await _supabase
            .from('tourism_trails')
            .update({
          'title': title,
          'description':
          description,
          'is_active': _isActive,
          'updated_at':
          DateTime.now()
              .toIso8601String(),
        }).eq('id', trailId);
      }

      // ========================================================
      // UPDATE EVENT RELATIONSHIPS
      // ========================================================

      await _supabase
          .from('tourism_trail_events')
          .delete()
          .eq(
        'tourism_trail_id',
        trailId,
      );

      int displayOrder = 1;

      for (final eventId
      in _selectedEventIds) {
        await _supabase
            .from('tourism_trail_events')
            .insert({
          'tourism_trail_id':
          trailId,
          'event_id': eventId,
          'display_order':
          displayOrder,
        });

        displayOrder++;
      }

      if (!mounted) return;

      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _showError(
        'Failed to save tourism trail: $e',
      );
    }
  }

  // ============================================================
  // SELECT EVENT
  // ============================================================

  void _toggleEvent(
      String eventId,
      ) {
    setState(() {
      if (_selectedEventIds
          .contains(eventId)) {
        _selectedEventIds
            .remove(eventId);
      } else {
        _selectedEventIds
            .add(eventId);
      }
    });
  }

  // ============================================================
  // EVENT ITEM
  // ============================================================

  Widget _buildEventItem(
      Map<String, dynamic> event,
      ) {
    final String eventId =
    event['id'].toString();

    final bool selected =
    _selectedEventIds
        .contains(eventId);

    final String title =
    (event['title'] ??
        'Untitled Event')
        .toString();

    final String location =
    (event['location'] ??
        'Location not specified')
        .toString();

    final String description =
    (event['description'] ?? '')
        .toString();

    return InkWell(
      onTap: () =>
          _toggleEvent(eventId),
      borderRadius:
      BorderRadius.circular(12),
      child: Container(
        margin:
        const EdgeInsets.only(
          bottom: 10,
        ),
        padding:
        const EdgeInsets.all(12),
        decoration:
        BoxDecoration(
          color: selected
              ? primaryBlue
              .withOpacity(0.07)
              : Colors.white,
          borderRadius:
          BorderRadius.circular(
            12,
          ),
          border: Border.all(
            color: selected
                ? primaryBlue
                : Colors.grey.shade300,
            width:
            selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment:
          CrossAxisAlignment
              .start,
          children: [
            Checkbox(
              value: selected,
              onChanged: (_) =>
                  _toggleEvent(
                    eventId,
                  ),
              activeColor:
              primaryBlue,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment
                    .start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow:
                    TextOverflow
                        .ellipsis,
                    style:
                    TextStyle(
                      fontWeight:
                      FontWeight
                          .w700,
                      color: navy,
                    ),
                  ),
                  const SizedBox(
                      height: 5),
                  Row(
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                    children: [
                      Icon(
                        Icons
                            .location_on_outlined,
                        size: 16,
                        color: Colors
                            .grey
                            .shade600,
                      ),
                      const SizedBox(
                          width: 4),
                      Expanded(
                        child: Text(
                          location,
                          maxLines: 2,
                          overflow:
                          TextOverflow
                              .ellipsis,
                          style:
                          TextStyle(
                            fontSize:
                            12,
                            color: Colors
                                .grey
                                .shade600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (description
                      .isNotEmpty) ...[
                    const SizedBox(
                        height: 5),
                    Text(
                      description,
                      maxLines: 2,
                      overflow:
                      TextOverflow
                          .ellipsis,
                      style:
                      TextStyle(
                        fontSize: 12,
                        color: Colors
                            .grey
                            .shade600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // ERROR
  // ============================================================

  void _showError(
      String message,
      ) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content:
          Text(message),
          backgroundColor:
          Colors.red.shade700,
          behavior:
          SnackBarBehavior.floating,
        ),
      );
  }

  // ============================================================
  // BUILD EDITOR
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final Size size =
        MediaQuery.of(context).size;

    final double dialogWidth =
    size.width < 600
        ? size.width * 0.96
        : size.width < 1000
        ? size.width * 0.90
        : 900;

    final double dialogHeight =
    size.height < 700
        ? size.height * 0.94
        : 750;

    return Dialog(
      insetPadding:
      EdgeInsets.symmetric(
        horizontal:
        size.width < 600 ? 8 : 20,
        vertical: 16,
      ),
      shape:
      RoundedRectangleBorder(
        borderRadius:
        BorderRadius.circular(18),
      ),
      child: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: Column(
          children: [
            // ==================================================
            // HEADER
            // ==================================================

            Container(
              padding:
              EdgeInsets.symmetric(
                horizontal:
                size.width < 600
                    ? 16
                    : 24,
                vertical: 18,
              ),
              decoration:
              const BoxDecoration(
                color: deepBlue,
                borderRadius:
                BorderRadius.only(
                  topLeft:
                  Radius.circular(
                    18,
                  ),
                  topRight:
                  Radius.circular(
                    18,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _isEditing
                          ? 'Edit Tourism Trail'
                          : 'Create Tourism Trail',
                      style:
                      TextStyle(
                        color:
                        Colors.white,
                        fontSize:
                        size.width <
                            600
                            ? 19
                            : 22,
                        fontWeight:
                        FontWeight
                            .bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed:
                    _isSaving
                        ? null
                        : () =>
                        Navigator.of(
                          context,
                        ).pop(),
                    icon:
                    const Icon(
                      Icons.close,
                      color:
                      Colors.white,
                    ),
                  ),
                ],
              ),
            ),

            // ==================================================
            // CONTENT
            // ==================================================

            Expanded(
              child: _isLoading
                  ? const Center(
                child:
                CircularProgressIndicator(),
              )
                  : Form(
                key: _formKey,
                child:
                SingleChildScrollView(
                  padding:
                  EdgeInsets.all(
                    size.width <
                        600
                        ? 16
                        : 24,
                  ),
                  child:
                  Column(
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                    children: [
                      Text(
                        'Trail Information',
                        style:
                        TextStyle(
                          fontSize:
                          18,
                          fontWeight:
                          FontWeight
                              .bold,
                          color:
                          navy,
                        ),
                      ),
                      const SizedBox(
                          height: 16),

                      // TITLE
                      TextFormField(
                        controller:
                        _titleController,
                        textInputAction:
                        TextInputAction
                            .next,
                        decoration:
                        InputDecoration(
                          labelText:
                          'Trail Title',
                          hintText:
                          'e.g. Penang Heritage Trail',
                          prefixIcon:
                          const Icon(
                            Icons
                                .route_outlined,
                          ),
                          border:
                          OutlineInputBorder(
                            borderRadius:
                            BorderRadius
                                .circular(
                              12,
                            ),
                          ),
                        ),
                        validator:
                            (value) {
                          if (value ==
                              null ||
                              value
                                  .trim()
                                  .isEmpty) {
                            return 'Please enter a trail title.';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(
                          height: 16),

                      // DESCRIPTION
                      TextFormField(
                        controller:
                        _descriptionController,
                        maxLines: 5,
                        decoration:
                        InputDecoration(
                          labelText:
                          'Description',
                          hintText:
                          'Describe this tourism trail...',
                          prefixIcon:
                          const Padding(
                            padding:
                            EdgeInsets.only(
                              bottom:
                              75,
                            ),
                            child:
                            Icon(
                              Icons
                                  .description_outlined,
                            ),
                          ),
                          border:
                          OutlineInputBorder(
                            borderRadius:
                            BorderRadius
                                .circular(
                              12,
                            ),
                          ),
                        ),
                        validator:
                            (value) {
                          if (value ==
                              null ||
                              value
                                  .trim()
                                  .isEmpty) {
                            return 'Please enter a trail description.';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(
                          height: 16),

                      // ACTIVE
                      Container(
                        decoration:
                        BoxDecoration(
                          color: Colors
                              .grey
                              .shade50,
                          borderRadius:
                          BorderRadius
                              .circular(
                            12,
                          ),
                          border:
                          Border.all(
                            color: Colors
                                .grey
                                .shade300,
                          ),
                        ),
                        child:
                        SwitchListTile(
                          title:
                          const Text(
                            'Active Tourism Trail',
                            style:
                            TextStyle(
                              fontWeight:
                              FontWeight
                                  .w600,
                            ),
                          ),
                          subtitle:
                          Text(
                            _isActive
                                ? 'Users can access this trail.'
                                : 'This trail is currently unavailable.',
                          ),
                          value:
                          _isActive,
                          activeColor:
                          primaryBlue,
                          onChanged:
                              (value) {
                            setState(
                                  () {
                                _isActive =
                                    value;
                              },
                            );
                          },
                        ),
                      ),

                      const SizedBox(
                          height: 28),

                      // EVENTS
                      Row(
                        children: [
                          Expanded(
                            child:
                            Text(
                              'Trail Events',
                              style:
                              TextStyle(
                                fontSize:
                                18,
                                fontWeight:
                                FontWeight
                                    .bold,
                                color:
                                navy,
                              ),
                            ),
                          ),
                          Container(
                            padding:
                            const EdgeInsets
                                .symmetric(
                              horizontal:
                              10,
                              vertical:
                              6,
                            ),
                            decoration:
                            BoxDecoration(
                              color:
                              primaryBlue
                                  .withOpacity(
                                0.1,
                              ),
                              borderRadius:
                              BorderRadius
                                  .circular(
                                20,
                              ),
                            ),
                            child:
                            Text(
                              '${_selectedEventIds.length} selected',
                              style:
                              const TextStyle(
                                color:
                                primaryBlue,
                                fontSize:
                                12,
                                fontWeight:
                                FontWeight
                                    .w700,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(
                          height: 6),

                      Text(
                        'Select the tourism events that belong to this trail.',
                        style:
                        TextStyle(
                          fontSize:
                          13,
                          color: Colors
                              .grey
                              .shade600,
                        ),
                      ),

                      const SizedBox(
                          height: 14),

                      if (_events
                          .isEmpty)
                        Container(
                          width:
                          double.infinity,
                          padding:
                          const EdgeInsets
                              .all(
                            20,
                          ),
                          decoration:
                          BoxDecoration(
                            color: Colors
                                .grey
                                .shade50,
                            borderRadius:
                            BorderRadius
                                .circular(
                              12,
                            ),
                            border:
                            Border.all(
                              color: Colors
                                  .grey
                                  .shade300,
                            ),
                          ),
                          child:
                          const Column(
                            children: [
                              Icon(
                                Icons
                                    .event_busy,
                                size:
                                40,
                                color:
                                Colors.grey,
                              ),
                              SizedBox(
                                  height:
                                  8),
                              Text(
                                'No active events available.',
                              ),
                            ],
                          ),
                        )
                      else
                        ListView
                            .builder(
                          shrinkWrap:
                          true,
                          physics:
                          const NeverScrollableScrollPhysics(),
                          itemCount:
                          _events
                              .length,
                          itemBuilder:
                              (
                              context,
                              index,
                              ) {
                            return _buildEventItem(
                              _events[
                              index],
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),

            // ==================================================
            // FOOTER
            // ==================================================

            Container(
              padding:
              EdgeInsets.all(
                size.width < 600
                    ? 12
                    : 18,
              ),
              decoration:
              BoxDecoration(
                color:
                Colors.grey.shade50,
                border: Border(
                  top: BorderSide(
                    color: Colors
                        .grey
                        .shade200,
                  ),
                ),
              ),
              child: SafeArea(
                top: false,
                child: LayoutBuilder(
                  builder:
                      (context,
                      constraints) {
                    final bool compact =
                        constraints
                            .maxWidth <
                            500;

                    if (compact) {
                      return Column(
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .stretch,
                        children: [
                          OutlinedButton(
                            onPressed:
                            _isSaving
                                ? null
                                : () =>
                                Navigator.of(
                                  context,
                                ).pop(),
                            child:
                            const Text(
                              'Cancel',
                            ),
                          ),
                          const SizedBox(
                              height: 8),
                          ElevatedButton(
                            onPressed:
                            _isSaving
                                ? null
                                : _saveTrail,
                            style:
                            ElevatedButton
                                .styleFrom(
                              backgroundColor:
                              primaryBlue,
                              foregroundColor:
                              Colors.white,
                            ),
                            child: _isSaving
                                ? const SizedBox(
                              width:
                              20,
                              height:
                              20,
                              child:
                              CircularProgressIndicator(
                                strokeWidth:
                                2,
                                color:
                                Colors.white,
                              ),
                            )
                                : Text(
                              _isEditing
                                  ? 'Save Changes'
                                  : 'Create Trail',
                            ),
                          ),
                        ],
                      );
                    }

                    return Row(
                      mainAxisAlignment:
                      MainAxisAlignment
                          .end,
                      children: [
                        OutlinedButton(
                          onPressed:
                          _isSaving
                              ? null
                              : () =>
                              Navigator.of(
                                context,
                              ).pop(),
                          child:
                          const Text(
                            'Cancel',
                          ),
                        ),
                        const SizedBox(
                            width: 12),
                        ElevatedButton(
                          onPressed:
                          _isSaving
                              ? null
                              : _saveTrail,
                          style:
                          ElevatedButton
                              .styleFrom(
                            backgroundColor:
                            primaryBlue,
                            foregroundColor:
                            Colors.white,
                            padding:
                            const EdgeInsets
                                .symmetric(
                              horizontal:
                              22,
                              vertical:
                              13,
                            ),
                          ),
                          child: _isSaving
                              ? const SizedBox(
                            width:
                            20,
                            height:
                            20,
                            child:
                            CircularProgressIndicator(
                              strokeWidth:
                              2,
                              color:
                              Colors.white,
                            ),
                          )
                              : Text(
                            _isEditing
                                ? 'Save Changes'
                                : 'Create Trail',
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// TOURISM TRAIL DETAILS DIALOG
// ============================================================================

class _TourismTrailDetailsDialog
    extends StatelessWidget {
  final Map<String, dynamic> trail;

  const _TourismTrailDetailsDialog({
    required this.trail,
  });

  @override
  Widget build(BuildContext context) {
    final Size size =
        MediaQuery.of(context).size;

    final bool isActive =
        trail['is_active'] == true;

    final String title =
    (trail['title'] ??
        'Untitled Trail')
        .toString();

    final String description =
    (trail['description'] ?? '')
        .toString();

    final List linkedEvents =
        trail['linked_events']
        as List? ??
            [];

    final double width =
    size.width < 600
        ? size.width * 0.94
        : size.width < 1000
        ? size.width * 0.85
        : 700;

    final double height =
    size.height < 700
        ? size.height * 0.90
        : 600;

    return Dialog(
      shape:
      RoundedRectangleBorder(
        borderRadius:
        BorderRadius.circular(18),
      ),
      child: SizedBox(
        width: width,
        height: height,
        child: Column(
          children: [
            // HEADER
            Container(
              padding:
              const EdgeInsets
                  .symmetric(
                horizontal: 20,
                vertical: 18,
              ),
              decoration:
              const BoxDecoration(
                color: deepBlue,
                borderRadius:
                BorderRadius.only(
                  topLeft:
                  Radius.circular(
                    18,
                  ),
                  topRight:
                  Radius.circular(
                    18,
                  ),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.route,
                    color: Colors.white,
                  ),
                  const SizedBox(
                      width: 10),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow:
                      TextOverflow
                          .ellipsis,
                      style:
                      const TextStyle(
                        color:
                        Colors.white,
                        fontSize: 20,
                        fontWeight:
                        FontWeight
                            .bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        Navigator.of(
                          context,
                        ).pop(),
                    icon:
                    const Icon(
                      Icons.close,
                      color:
                      Colors.white,
                    ),
                  ),
                ],
              ),
            ),

            // CONTENT
            Expanded(
              child:
              SingleChildScrollView(
                padding:
                const EdgeInsets
                    .all(22),
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Status',
                          style:
                          TextStyle(
                            fontWeight:
                            FontWeight
                                .w600,
                          ),
                        ),
                        const SizedBox(
                            width: 10),
                        Container(
                          padding:
                          const EdgeInsets
                              .symmetric(
                            horizontal:
                            10,
                            vertical: 5,
                          ),
                          decoration:
                          BoxDecoration(
                            color: isActive
                                ? Colors
                                .green
                                .withOpacity(
                                0.1)
                                : Colors
                                .grey
                                .withOpacity(
                                0.1),
                            borderRadius:
                            BorderRadius
                                .circular(
                              20,
                            ),
                          ),
                          child: Text(
                            isActive
                                ? 'Active'
                                : 'Inactive',
                            style: TextStyle(
                              color: isActive
                                  ? Colors
                                  .green
                                  .shade700
                                  : Colors
                                  .grey
                                  .shade700,
                              fontWeight:
                              FontWeight
                                  .w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(
                        height: 22),

                    Text(
                      'Description',
                      style:
                      TextStyle(
                        fontSize: 16,
                        fontWeight:
                        FontWeight
                            .bold,
                        color: navy,
                      ),
                    ),

                    const SizedBox(
                        height: 8),

                    Text(
                      description
                          .isEmpty
                          ? 'No description provided.'
                          : description,
                      style: TextStyle(
                        color: Colors
                            .grey
                            .shade700,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(
                        height: 26),

                    Row(
                      children: [
                        Text(
                          'Linked Events',
                          style:
                          TextStyle(
                            fontSize: 16,
                            fontWeight:
                            FontWeight
                                .bold,
                            color: navy,
                          ),
                        ),
                        const SizedBox(
                            width: 8),
                        Container(
                          padding:
                          const EdgeInsets
                              .symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration:
                          BoxDecoration(
                            color:
                            primaryBlue
                                .withOpacity(
                              0.1,
                            ),
                            borderRadius:
                            BorderRadius
                                .circular(
                              20,
                            ),
                          ),
                          child: Text(
                            '${linkedEvents.length}',
                            style:
                            const TextStyle(
                              color:
                              primaryBlue,
                              fontSize: 12,
                              fontWeight:
                              FontWeight
                                  .bold,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(
                        height: 12),

                    if (linkedEvents
                        .isEmpty)
                      Container(
                        width:
                        double.infinity,
                        padding:
                        const EdgeInsets
                            .all(
                          20,
                        ),
                        decoration:
                        BoxDecoration(
                          color: Colors
                              .grey
                              .shade50,
                          borderRadius:
                          BorderRadius
                              .circular(
                            12,
                          ),
                        ),
                        child:
                        const Text(
                          'No events are linked to this tourism trail.',
                        ),
                      )
                    else
                      ...linkedEvents
                          .map(
                            (item) {
                          final event =
                          item[
                          'event'];

                          final Map<
                              String,
                              dynamic>
                          eventMap =
                          event
                          is Map<
                              String,
                              dynamic>
                              ? event
                              : Map<
                              String,
                              dynamic>.from(
                            event
                            as Map,
                          );

                          final String
                          eventTitle =
                          (eventMap[
                          'title'] ??
                              'Untitled Event')
                              .toString();

                          final String
                          location =
                          (eventMap[
                          'location'] ??
                              'Location not specified')
                              .toString();

                          return Container(
                            width:
                            double.infinity,
                            margin:
                            const EdgeInsets
                                .only(
                              bottom: 10,
                            ),
                            padding:
                            const EdgeInsets
                                .all(
                              14,
                            ),
                            decoration:
                            BoxDecoration(
                              border:
                              Border.all(
                                color: Colors
                                    .grey
                                    .shade300,
                              ),
                              borderRadius:
                              BorderRadius
                                  .circular(
                                12,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment:
                              CrossAxisAlignment
                                  .start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration:
                                  BoxDecoration(
                                    color: yellow
                                        .withOpacity(
                                      0.15,
                                    ),
                                    borderRadius:
                                    BorderRadius
                                        .circular(
                                      10,
                                    ),
                                  ),
                                  child:
                                  const Icon(
                                    Icons.event,
                                    color:
                                    yellow,
                                  ),
                                ),
                                const SizedBox(
                                    width: 12),
                                Expanded(
                                  child:
                                  Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment
                                        .start,
                                    children: [
                                      Text(
                                        eventTitle,
                                        maxLines:
                                        2,
                                        overflow:
                                        TextOverflow
                                            .ellipsis,
                                        style:
                                        const TextStyle(
                                          fontWeight:
                                          FontWeight
                                              .w700,
                                        ),
                                      ),
                                      const SizedBox(
                                          height:
                                          5),
                                      Text(
                                        location,
                                        maxLines:
                                        2,
                                        overflow:
                                        TextOverflow
                                            .ellipsis,
                                        style:
                                        TextStyle(
                                          fontSize:
                                          12,
                                          color: Colors
                                              .grey
                                              .shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),

            // FOOTER
            Container(
              padding:
              const EdgeInsets.all(
                16,
              ),
              decoration:
              BoxDecoration(
                color:
                Colors.grey.shade50,
                border: Border(
                  top: BorderSide(
                    color: Colors
                        .grey
                        .shade200,
                  ),
                ),
              ),
              child: Align(
                alignment:
                Alignment.centerRight,
                child:
                ElevatedButton(
                  onPressed: () =>
                      Navigator.of(
                        context,
                      ).pop(),
                  style:
                  ElevatedButton
                      .styleFrom(
                    backgroundColor:
                    primaryBlue,
                    foregroundColor:
                    Colors.white,
                  ),
                  child:
                  const Text(
                    'Close',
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