import 'package:flutter/material.dart';
import '../../database/database_link.dart';

class TravelContentMenuScreen extends StatefulWidget {
  const TravelContentMenuScreen({super.key});

  @override
  State<TravelContentMenuScreen> createState() => _TravelContentMenuScreenState();
}

class _TravelContentMenuScreenState extends State<TravelContentMenuScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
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
        title: const Text('Travel Content Management', style: TextStyle(color: Color(0xFF102257), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Color(0xFF102257)),
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF2E7CF6),
          unselectedLabelColor: const Color(0xFF7A8499),
          indicatorColor: const Color(0xFF2E7CF6),
          tabs: const [
            Tab(icon: Icon(Icons.place_rounded), text: 'Attractions'),
            Tab(icon: Icon(Icons.event_rounded), text: 'Events'),
            Tab(icon: Icon(Icons.alt_route_rounded), text: 'Trails'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _ManageAttractionsTab(),
          _ManageEventsTab(),
          _ManageTrailsTab(),
        ],
      ),
    );
  }
}

// ==========================================
// TAB 1: ATTRACTIONS MANAGEMENT (PLACES)
// ==========================================
class _ManageAttractionsTab extends StatefulWidget {
  const _ManageAttractionsTab();

  @override
  State<_ManageAttractionsTab> createState() => _ManageAttractionsTabState();
}

class _ManageAttractionsTabState extends State<_ManageAttractionsTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _places = [];

  @override
  void initState() {
    super.initState();
    _fetchPlaces();
  }

  Future<void> _fetchPlaces() async {
    setState(() => _loading = true);
    try {
      final res = await DatabaseLink.client.from('places').select('*').order('created_at', ascending: false);
      setState(() {
        _places = List<Map<String, dynamic>>.from(res);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  void _showPlaceForm([Map<String, dynamic>? place]) {
    final isEdit = place != null;
    final nameCtrl = TextEditingController(text: place?['name'] ?? '');
    final cityCtrl = TextEditingController(text: place?['city'] ?? '');
    final stateCtrl = TextEditingController(text: place?['state'] ?? '');
    final feeCtrl = TextEditingController(text: (place?['entry_fee'] ?? 0).toString());
    final descCtrl = TextEditingController(text: place?['description'] ?? '');
    final latCtrl = TextEditingController(text: (place?['latitude'] ?? 3.1390).toString());
    final lngCtrl = TextEditingController(text: (place?['longitude'] ?? 101.6869).toString());

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Edit Attraction' : 'Add Attraction'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Attraction Name')),
              TextField(controller: cityCtrl, decoration: const InputDecoration(labelText: 'City')),
              TextField(controller: stateCtrl, decoration: const InputDecoration(labelText: 'State')),
              TextField(controller: feeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Entry Fee (MYR)')),
              TextField(controller: latCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Latitude')),
              TextField(controller: lngCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Longitude')),
              TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final payload = {
                'name': nameCtrl.text.trim(),
                'city': cityCtrl.text.trim(),
                'state': stateCtrl.text.trim(),
                'entry_fee': double.tryParse(feeCtrl.text) ?? 0,
                'latitude': double.tryParse(latCtrl.text) ?? 3.1390,
                'longitude': double.tryParse(lngCtrl.text) ?? 101.6869,
                'description': descCtrl.text.trim(),
                'updated_at': DateTime.now().toIso8601String(),
              };

              if (isEdit) {
                await DatabaseLink.client.from('places').update(payload).eq('id', place['id']);
              } else {
                await DatabaseLink.client.from('places').insert(payload);
              }
              if (mounted) {
                Navigator.pop(ctx);
                _fetchPlaces();
              }
            },
            child: Text(isEdit ? 'Save' : 'Create'),
          )
        ],
      ),
    );
  }

  Future<void> _deletePlace(String id) async {
    await DatabaseLink.client.from('places').delete().eq('id', id);
    _fetchPlaces();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showPlaceForm(),
        backgroundColor: const Color(0xFF2E7CF6),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _places.length,
        itemBuilder: (ctx, i) {
          final p = _places[i];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              title: Text(p['name'] ?? 'Unnamed', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${p['city']}, ${p['state']} • RM${p['entry_fee']}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showPlaceForm(p)),
                  IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deletePlace(p['id'])),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ==========================================
// TAB 2: CULTURAL EVENTS MANAGEMENT
// ==========================================
class _ManageEventsTab extends StatefulWidget {
  const _ManageEventsTab();

  @override
  State<_ManageEventsTab> createState() => _ManageEventsTabState();
}

class _ManageEventsTabState extends State<_ManageEventsTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _events = [];

  @override
  void initState() {
    super.initState();
    _fetchEvents();
  }

  Future<void> _fetchEvents() async {
    setState(() => _loading = true);
    try {
      final res = await DatabaseLink.client.from('events').select('*').order('created_at', ascending: false);
      setState(() {
        _events = List<Map<String, dynamic>>.from(res);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  void _showEventForm([Map<String, dynamic>? event]) {
    final isEdit = event != null;
    final idCtrl = TextEditingController(text: event?['id'] ?? 'evt_${DateTime.now().millisecondsSinceEpoch}');
    final titleCtrl = TextEditingController(text: event?['title'] ?? '');
    final locationCtrl = TextEditingController(text: event?['location'] ?? '');
    final descCtrl = TextEditingController(text: event?['description'] ?? '');
    String category = event?['category'] ?? 'Festivals & Celebrations';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Edit Event' : 'Add Event'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isEdit) TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Event ID')),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Event Title')),
              DropdownButtonFormField<String>(
                value: category,
                items: [
                  'Festivals & Celebrations',
                  'Heritage Activities',
                  'Workshops & Experiences',
                  'Arts & Exhibitions',
                  'Performances & Shows',
                  'Sports & Activities'
                ]
                    .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12))))
                    .toList(),
                onChanged: (val) => category = val ?? category,
                decoration: const InputDecoration(labelText: 'Category'),
              ),
              TextField(controller: locationCtrl, decoration: const InputDecoration(labelText: 'Location')),
              TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final payload = {
                'id': idCtrl.text.trim(),
                'title': titleCtrl.text.trim(),
                'category': category,
                'location': locationCtrl.text.trim(),
                'description': descCtrl.text.trim(),
                'about': descCtrl.text.trim(),
                'tip': 'Enjoy your visit!',
                'date_text': 'Upcoming',
                'time_text': 'Full Day',
                'duration_text': '2 hours',
                'active': true,
              };

              if (isEdit) {
                await DatabaseLink.client.from('events').update(payload).eq('id', event['id']);
              } else {
                await DatabaseLink.client.from('events').insert(payload);
              }
              if (mounted) {
                Navigator.pop(ctx);
                _fetchEvents();
              }
            },
            child: Text(isEdit ? 'Save' : 'Create'),
          )
        ],
      ),
    );
  }

  Future<void> _deleteEvent(String id) async {
    await DatabaseLink.client.from('events').delete().eq('id', id);
    _fetchEvents();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showEventForm(),
        backgroundColor: const Color(0xFF2E7CF6),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _events.length,
        itemBuilder: (ctx, i) {
          final ev = _events[i];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              title: Text(ev['title'] ?? 'Event', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${ev['category']} • ${ev['location']}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showEventForm(ev)),
                  IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteEvent(ev['id'])),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ==========================================
// TAB 3: TOURISM TRAILS MANAGEMENT
// ==========================================
class _ManageTrailsTab extends StatefulWidget {
  const _ManageTrailsTab();

  @override
  State<_ManageTrailsTab> createState() => _ManageTrailsTabState();
}

class _ManageTrailsTabState extends State<_ManageTrailsTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _trails = [];

  @override
  void initState() {
    super.initState();
    _fetchTrails();
  }

  Future<void> _fetchTrails() async {
    setState(() => _loading = true);
    try {
      final res = await DatabaseLink.client.from('transit_route').select('*');
      setState(() {
        _trails = List<Map<String, dynamic>>.from(res);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  void _showTrailForm([Map<String, dynamic>? trail]) {
    final isEdit = trail != null;
    final idCtrl = TextEditingController(text: trail?['route_id'] ?? 'trail_${DateTime.now().millisecondsSinceEpoch}');
    final shortNameCtrl = TextEditingController(text: trail?['route_short_name'] ?? '');
    final longNameCtrl = TextEditingController(text: trail?['route_long_name'] ?? '');
    final startPointCtrl = TextEditingController(text: trail?['start_point'] ?? '');
    final endPointCtrl = TextEditingController(text: trail?['end_point'] ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Edit Trail' : 'Add Trail'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isEdit) TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Route ID')),
              TextField(controller: shortNameCtrl, decoration: const InputDecoration(labelText: 'Trail Code/Short Name')),
              TextField(controller: longNameCtrl, decoration: const InputDecoration(labelText: 'Trail Full Name')),
              TextField(controller: startPointCtrl, decoration: const InputDecoration(labelText: 'Start Point')),
              TextField(controller: endPointCtrl, decoration: const InputDecoration(labelText: 'End Point')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final payload = {
                'route_id': idCtrl.text.trim(),
                'route_short_name': shortNameCtrl.text.trim(),
                'route_long_name': longNameCtrl.text.trim(),
                'start_point': startPointCtrl.text.trim(),
                'end_point': endPointCtrl.text.trim(),
                'route_type': 3,
              };

              if (isEdit) {
                await DatabaseLink.client.from('transit_route').update(payload).eq('route_id', trail['route_id']);
              } else {
                await DatabaseLink.client.from('transit_route').insert(payload);
              }
              if (mounted) {
                Navigator.pop(ctx);
                _fetchTrails();
              }
            },
            child: Text(isEdit ? 'Save' : 'Create'),
          )
        ],
      ),
    );
  }

  Future<void> _deleteTrail(String routeId) async {
    await DatabaseLink.client.from('transit_route').delete().eq('route_id', routeId);
    _fetchTrails();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showTrailForm(),
        backgroundColor: const Color(0xFF2E7CF6),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _trails.length,
        itemBuilder: (ctx, i) {
          final t = _trails[i];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              title: Text('[${t['route_short_name'] ?? 'Route'}] ${t['route_long_name'] ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('From ${t['start_point'] ?? 'A'} to ${t['end_point'] ?? 'B'}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showTrailForm(t)),
                  IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteTrail(t['route_id'])),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}