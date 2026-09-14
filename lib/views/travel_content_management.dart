import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/database_link.dart';

const Color deepBlue = Color(0xFF064A86);
const Color navy = Color(0xFF102257);
const Color primaryBlue = Color(0xFF2E7CF6);
const Color yellow = Color(0xFFFFB51B);

const List<String> eventCategories = [
  'Festivals & Celebrations',
  'Heritage Activities',
  'Workshops & Experiences',
  'Arts & Exhibitions',
  'Performances & Shows',
  'Sports & Activities',
];

class TravelContentMenuScreen extends StatefulWidget {
  const TravelContentMenuScreen({super.key});

  @override
  State<TravelContentMenuScreen> createState() =>
      _TravelContentMenuScreenState();
}

class _TravelContentMenuScreenState
    extends State<TravelContentMenuScreen> {
  int _selectedIndex = 0;

  final List<Widget> _pages = const [
    ManageAttractionsTab(),
    ManageHeritageTab(),
    ManageEventsTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        backgroundColor: deepBlue,
        foregroundColor: Colors.white,
        title: const Text(
          'Tourism Content Management',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.place_outlined),
            selectedIcon: Icon(Icons.place),
            label: 'Attractions',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_outlined),
            selectedIcon: Icon(Icons.account_balance),
            label: 'Heritage',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_outlined),
            selectedIcon: Icon(Icons.event),
            label: 'Events',
          ),
        ],
      ),
    );
  }
}

// ============================================================
// ATTRACTIONS
// ============================================================

class ManageAttractionsTab extends StatefulWidget {
  const ManageAttractionsTab({super.key});

  @override
  State<ManageAttractionsTab> createState() =>
      _ManageAttractionsTabState();
}

class _ManageAttractionsTabState
    extends State<ManageAttractionsTab> {
  final SupabaseClient _supabase = DatabaseLink.client;

  final TextEditingController _searchController =
  TextEditingController();

  List<Map<String, dynamic>> _places = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();

    _searchController.addListener(() {
      setState(() {});
    });

    _loadPlaces();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPlaces() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await _supabase
          .from('places')
          .select()
          .order('name', ascending: true);

      if (!mounted) return;

      setState(() {
        _places = List<Map<String, dynamic>>.from(response);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage(
        context,
        'Failed to load attractions: $e',
        isError: true,
      );
    }
  }

  List<Map<String, dynamic>> get _filteredPlaces {
    final query =
    _searchController.text.trim().toLowerCase();

    if (query.isEmpty) {
      return _places;
    }

    return _places.where((place) {
      final name =
          place['name']?.toString().toLowerCase() ?? '';

      final city =
          place['city']?.toString().toLowerCase() ?? '';

      final address =
          place['address']?.toString().toLowerCase() ?? '';

      final description =
          place['description']?.toString().toLowerCase() ?? '';

      return name.contains(query) ||
          city.contains(query) ||
          address.contains(query) ||
          description.contains(query);
    }).toList();
  }

  Future<void> _openAddDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => const AttractionFormDialog(),
    );

    if (result == true) {
      _loadPlaces();
    }
  }

  Future<void> _openEditDialog(
      Map<String, dynamic> place,
      ) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AttractionFormDialog(
        place: place,
      ),
    );

    if (result == true) {
      _loadPlaces();
    }
  }

  Future<void> _toggleActive(
      Map<String, dynamic> place,
      ) async {
    final currentStatus = place['is_active'] == true;

    try {
      await _supabase
          .from('places')
          .update({
        'is_active': !currentStatus,
      })
          .eq('id', place['id']);

      _loadPlaces();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        context,
        'Failed to update attraction: $e',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final places = _filteredPlaces;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search attractions...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon:
                    _searchController.text.isNotEmpty
                        ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                      },
                    )
                        : null,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius:
                      BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FloatingActionButton(
                backgroundColor: primaryBlue,
                foregroundColor: Colors.white,
                onPressed: _openAddDialog,
                child: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(
            child: CircularProgressIndicator(),
          )
              : places.isEmpty
              ? const Center(
            child: Text(
              'No attractions found.',
              style: TextStyle(
                color: Colors.grey,
              ),
            ),
          )
              : RefreshIndicator(
            onRefresh: _loadPlaces,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                20,
              ),
              itemCount: places.length,
              itemBuilder: (context, index) {
                final place = places[index];

                return _AttractionCard(
                  place: place,
                  onEdit: () =>
                      _openEditDialog(place),
                  onToggle: () =>
                      _toggleActive(place),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _AttractionCard extends StatelessWidget {
  final Map<String, dynamic> place;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  const _AttractionCard({
    required this.place,
    required this.onEdit,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final name =
        place['name']?.toString() ?? 'Unnamed Attraction';

    final address =
        place['address']?.toString() ?? 'No address';

    final city =
        place['city']?.toString() ?? 'Unknown area';

    final description =
        place['description']?.toString() ?? '';

    final rating = place['rating'];

    final fee = place['entry_fee'];

    final duration =
    place['average_visit_minutes'];

    final isActive = place['is_active'] == true;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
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
                    name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: navy,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') {
                      onEdit();
                    } else if (value == 'toggle') {
                      onToggle();
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: ListTile(
                        leading: Icon(Icons.edit),
                        title: Text('Edit'),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'toggle',
                      child: ListTile(
                        leading: Icon(
                          Icons.power_settings_new,
                        ),
                        title: Text(
                          'Activate / Deactivate',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 8),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _InfoChip(
                  icon: Icons.location_city,
                  text: city,
                ),
                _InfoChip(
                  icon: Icons.payments_outlined,
                  text:
                  'RM ${_formatNumber(fee)}',
                ),
                _InfoChip(
                  icon: Icons.access_time,
                  text:
                  '${duration ?? 60} min',
                ),
                if (rating != null)
                  _InfoChip(
                    icon: Icons.star,
                    text: '$rating',
                  ),
              ],
            ),

            const SizedBox(height: 10),

            Row(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 20,
                  color: primaryBlue,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    address,
                    style: const TextStyle(
                      color: Colors.black87,
                    ),
                  ),
                ),
              ],
            ),

            if (description.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.black54,
                ),
              ),
            ],

            const SizedBox(height: 12),

            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isActive
                      ? Colors.green.withOpacity(0.1)
                      : Colors.red.withOpacity(0.1),
                  borderRadius:
                  BorderRadius.circular(20),
                ),
                child: Text(
                  isActive
                      ? 'Active'
                      : 'Inactive',
                  style: TextStyle(
                    color: isActive
                        ? Colors.green
                        : Colors.red,
                    fontWeight: FontWeight.bold,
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

// ============================================================
// ATTRACTION FORM
// ============================================================

class AttractionFormDialog extends StatefulWidget {
  final Map<String, dynamic>? place;

  const AttractionFormDialog({
    super.key,
    this.place,
  });

  @override
  State<AttractionFormDialog> createState() =>
      _AttractionFormDialogState();
}

class _AttractionFormDialogState
    extends State<AttractionFormDialog> {
  final SupabaseClient _supabase = DatabaseLink.client;

  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController =
  TextEditingController();

  final TextEditingController _addressController =
  TextEditingController();

  final TextEditingController _descriptionController =
  TextEditingController();

  final TextEditingController _entryFeeController =
  TextEditingController();

  final TextEditingController _visitMinutesController =
  TextEditingController();

  final TextEditingController _ratingController =
  TextEditingController();

  Timer? _addressDetectionTimer;

  double? _latitude;
  double? _longitude;

  String? _detectedCity;

  bool _isSaving = false;
  bool _isDetectingAddress = false;

  int _geocodeRequestId = 0;

  bool get _isEditing => widget.place != null;

  @override
  void initState() {
    super.initState();

    if (_isEditing) {
      final place = widget.place!;

      _nameController.text =
          place['name']?.toString() ?? '';

      _addressController.text =
          place['address']?.toString() ?? '';

      _descriptionController.text =
          place['description']?.toString() ?? '';

      _entryFeeController.text =
          place['entry_fee']?.toString() ?? '';

      _visitMinutesController.text =
          place['average_visit_minutes']
              ?.toString() ??
              '';

      _ratingController.text =
          place['rating']?.toString() ?? '';

      _latitude = _toDouble(place['latitude']);

      _longitude = _toDouble(place['longitude']);

      _detectedCity =
          place['city']?.toString();
    }

    _nameController.addListener(
      _onAttractionNameChanged,
    );
  }

  @override
  void dispose() {
    _addressDetectionTimer?.cancel();

    _nameController.dispose();
    _addressController.dispose();
    _descriptionController.dispose();
    _entryFeeController.dispose();
    _visitMinutesController.dispose();
    _ratingController.dispose();

    super.dispose();
  }

  void _onAttractionNameChanged() {
    if (_isSaving) return;

    _addressDetectionTimer?.cancel();

    final name =
    _nameController.text.trim();

    if (name.isEmpty) {
      if (mounted) {
        setState(() {
          _addressController.clear();
          _latitude = null;
          _longitude = null;
          _detectedCity = null;
        });
      }

      return;
    }

    if (name.length < 3) {
      return;
    }

    _addressDetectionTimer = Timer(
      const Duration(milliseconds: 1000),
          () {
        if (!mounted) return;

        _autoDetectAddress();
      },
    );
  }

  Future<void> _autoDetectAddress() async {
    final requestId =
    ++_geocodeRequestId;

    final name =
    _nameController.text.trim();

    if (name.length < 3) {
      return;
    }

    setState(() {
      _isDetectingAddress = true;
    });

    try {
      final query =
          '$name, Penang, Malaysia';

      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/search',
        {
          'q': query,
          'format': 'json',
          'addressdetails': '1',
          'limit': '1',
        },
      );

      final response = await http.get(
        uri,
        headers: {
          'User-Agent':
          'MalaysiaGO/1.0 (tourism content management)',
          'Accept-Language': 'en',
        },
      );

      if (requestId != _geocodeRequestId) {
        return;
      }

      if (response.statusCode != 200) {
        throw Exception(
          'Address service returned '
              '${response.statusCode}.',
        );
      }

      final List<dynamic> results =
      jsonDecode(response.body);

      if (results.isEmpty) {
        throw Exception(
          'No address was found for this attraction.',
        );
      }

      final first =
      results.first as Map<String, dynamic>;

      final displayName =
          first['display_name']
              ?.toString() ??
              '';

      final lat =
      double.tryParse(
        first['lat']?.toString() ?? '',
      );

      final lon =
      double.tryParse(
        first['lon']?.toString() ?? '',
      );

      final addressDetails =
      first['address']
      as Map<String, dynamic>?;

      final detectedCity =
          addressDetails?['city']
              ?.toString() ??
              addressDetails?['town']
                  ?.toString() ??
              addressDetails?['municipality']
                  ?.toString() ??
              addressDetails?['suburb']
                  ?.toString() ??
              addressDetails?['village']
                  ?.toString() ??
              '';

      if (displayName.isEmpty ||
          lat == null ||
          lon == null) {
        throw Exception(
          'Incomplete location information '
              'was returned.',
        );
      }

      if (lat < -90 ||
          lat > 90 ||
          lon < -180 ||
          lon > 180) {
        throw Exception(
          'Invalid coordinates were returned.',
        );
      }

      if (!mounted ||
          requestId != _geocodeRequestId) {
        return;
      }

      setState(() {
        _addressController.text =
            displayName;

        _latitude = lat;
        _longitude = lon;

        _detectedCity =
        detectedCity.isNotEmpty
            ? detectedCity
            : null;

        _isDetectingAddress = false;
      });
    } catch (e) {
      if (!mounted ||
          requestId != _geocodeRequestId) {
        return;
      }

      setState(() {
        _isDetectingAddress = false;
        _addressController.clear();
        _latitude = null;
        _longitude = null;
        _detectedCity = null;
      });
    }
  }

  String? _validateName(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Attraction name is required.';
    }

    if (text.length < 3) {
      return 'Attraction name must be at least 3 characters.';
    }

    if (text.length > 150) {
      return 'Attraction name must not exceed 150 characters.';
    }

    return null;
  }

  String? _validateAddress(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Address could not be detected.';
    }

    if (_latitude == null ||
        _longitude == null) {
      return 'Valid coordinates have not been detected.';
    }

    return null;
  }

  String? _validateDescription(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Description is required.';
    }

    if (text.length < 20) {
      return 'Description must be at least 20 characters.';
    }

    if (text.length > 2000) {
      return 'Description must not exceed 2000 characters.';
    }

    return null;
  }

  String? _validateEntryFee(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Entry fee is required.';
    }

    final fee = double.tryParse(text);

    if (fee == null) {
      return 'Enter a valid number.';
    }

    if (fee < 0) {
      return 'Entry fee cannot be negative.';
    }

    return null;
  }

  String? _validateVisitDuration(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Visit duration is required.';
    }

    final minutes = int.tryParse(text);

    if (minutes == null) {
      return 'Enter a whole number.';
    }

    if (minutes <= 0) {
      return 'Visit duration must be greater than 0.';
    }

    return null;
  }

  String? _validateRating(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Rating is required.';
    }

    final rating = double.tryParse(text);

    if (rating == null) {
      return 'Enter a valid rating.';
    }

    if (rating < 0 || rating > 5) {
      return 'Rating must be between 0 and 5.';
    }

    return null;
  }

  Future<void> _saveAttraction() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_isDetectingAddress) {
      _showMessage(
        context,
        'Please wait for the address detection to finish.',
        isError: true,
      );
      return;
    }

    if (_latitude == null ||
        _longitude == null ||
        _addressController.text.trim().isEmpty) {
      _showMessage(
        context,
        'Please enter a valid attraction name and wait for the address to be detected.',
        isError: true,
      );
      return;
    }

    if (_detectedCity == null ||
        _detectedCity!.trim().isEmpty) {
      _showMessage(
        context,
        'The system could not determine the attraction area from the detected address.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final data = <String, dynamic>{
        'name':
        _nameController.text.trim(),

        'city':
        _detectedCity!.trim(),

        'state': 'Penang',

        'address':
        _addressController.text.trim(),

        'description':
        _descriptionController.text.trim(),

        'latitude':
        _latitude,

        'longitude':
        _longitude,

        'entry_fee':
        double.parse(
          _entryFeeController.text.trim(),
        ),

        'average_visit_minutes':
        int.parse(
          _visitMinutesController.text.trim(),
        ),

        'rating':
        double.parse(
          _ratingController.text.trim(),
        ),
      };

      if (_isEditing) {
        await _supabase
            .from('places')
            .update(data)
            .eq('id', widget.place!['id']);
      } else {
        data['is_active'] = true;

        await _supabase
            .from('places')
            .insert(data);
      }

      if (!mounted) return;

      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _showMessage(
        context,
        'Failed to save attraction: $e',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ResponsiveDialog(
      title: _isEditing
          ? 'Edit Attraction'
          : 'Add Attraction',
      onClose: _isSaving
          ? null
          : () => Navigator.pop(context),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _nameController,
                      enabled: !_isSaving,
                      validator: _validateName,
                      decoration:
                      _inputDecoration(
                        'Attraction Name *',
                        Icons.place,
                        helperText:
                        'Address and location will be detected automatically.',
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _addressController,
                      readOnly: true,
                      validator: _validateAddress,
                      decoration:
                      _inputDecoration(
                        'Auto-Detected Address *',
                        Icons.location_on,
                        suffixIcon:
                        _isDetectingAddress
                            ? const Padding(
                          padding:
                          EdgeInsets.all(12),
                          child:
                          SizedBox(
                            width: 18,
                            height: 18,
                            child:
                            CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          ),
                        )
                            : Icon(
                          _addressController
                              .text
                              .isNotEmpty
                              ? Icons.check_circle
                              : Icons.search,
                          color:
                          _addressController
                              .text
                              .isNotEmpty
                              ? Colors.green
                              : Colors.grey,
                        ),
                      ),
                    ),

                    if (_detectedCity != null &&
                        _detectedCity!
                            .trim()
                            .isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment:
                        Alignment.centerLeft,
                        child: Text(
                          'Detected Area: $_detectedCity',
                          style: const TextStyle(
                            color: primaryBlue,
                            fontWeight:
                            FontWeight.w600,
                          ),
                        ),
                      ),
                    ],

                    if (_latitude != null &&
                        _longitude != null) ...[
                      const SizedBox(height: 4),
                      Align(
                        alignment:
                        Alignment.centerLeft,
                        child: Text(
                          'Coordinates: ${_latitude!.toStringAsFixed(6)}, '
                              '${_longitude!.toStringAsFixed(6)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _descriptionController,
                      enabled: !_isSaving,
                      validator:
                      _validateDescription,
                      maxLines: 5,
                      maxLength: 2000,
                      decoration:
                      _inputDecoration(
                        'Description *',
                        Icons.description_outlined,
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _entryFeeController,
                      enabled: !_isSaving,
                      validator:
                      _validateEntryFee,
                      keyboardType:
                      const TextInputType
                          .numberWithOptions(
                        decimal: true,
                      ),
                      decoration:
                      _inputDecoration(
                        'Entry Fee (RM) *',
                        Icons.payments_outlined,
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _visitMinutesController,
                      enabled: !_isSaving,
                      validator:
                      _validateVisitDuration,
                      keyboardType:
                      TextInputType.number,
                      decoration:
                      _inputDecoration(
                        'Average Visit Duration (minutes) *',
                        Icons.access_time,
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _ratingController,
                      enabled: !_isSaving,
                      validator:
                      _validateRating,
                      keyboardType:
                      const TextInputType
                          .numberWithOptions(
                        decimal: true,
                      ),
                      decoration:
                      _inputDecoration(
                        'Rating (0–5) *',
                        Icons.star,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            _DialogActions(
              isSaving: _isSaving,
              onCancel: () =>
                  Navigator.pop(context),
              onSave: _saveAttraction,
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// HERITAGE
// ============================================================

class ManageHeritageTab extends StatefulWidget {
  const ManageHeritageTab({super.key});

  @override
  State<ManageHeritageTab> createState() =>
      _ManageHeritageTabState();
}

class _ManageHeritageTabState
    extends State<ManageHeritageTab> {
  final SupabaseClient _supabase = DatabaseLink.client;

  final TextEditingController _searchController =
  TextEditingController();

  List<Map<String, dynamic>> _heritage = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();

    _searchController.addListener(() {
      setState(() {});
    });

    _loadHeritage();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadHeritage() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final response = await _supabase
          .from('historical_places')
          .select(
        'id, place_id, recognition_label, '
            'heritage_title, heritage_description, '
            'built_year, cultural_significance, '
            'is_active, places(name, city, address)',
      )
          .order(
        'heritage_title',
        ascending: true,
      );

      if (!mounted) return;

      setState(() {
        _heritage =
        List<Map<String, dynamic>>.from(
          response,
        );

        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage(
        context,
        'Failed to load heritage content: $e',
        isError: true,
      );
    }
  }

  List<Map<String, dynamic>> get _filteredHeritage {
    final query =
    _searchController.text.trim().toLowerCase();

    if (query.isEmpty) {
      return _heritage;
    }

    return _heritage.where((item) {
      final title =
          item['heritage_title']
              ?.toString()
              .toLowerCase() ??
              '';

      final label =
          item['recognition_label']
              ?.toString()
              .toLowerCase() ??
              '';

      final place =
      item['places'];

      final placeName =
      place is Map
          ? place['name']
          ?.toString()
          .toLowerCase() ??
          ''
          : '';

      return title.contains(query) ||
          label.contains(query) ||
          placeName.contains(query);
    }).toList();
  }

  Future<void> _openAddDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) =>
      const HeritageFormDialog(),
    );

    if (result == true) {
      _loadHeritage();
    }
  }

  Future<void> _openEditDialog(
      Map<String, dynamic> item,
      ) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => HeritageFormDialog(
        heritage: item,
      ),
    );

    if (result == true) {
      _loadHeritage();
    }
  }

  Future<void> _toggleActive(
      Map<String, dynamic> item,
      ) async {
    final currentStatus =
        item['is_active'] == true;

    try {
      await _supabase
          .from('historical_places')
          .update({
        'is_active': !currentStatus,
      })
          .eq('id', item['id']);

      _loadHeritage();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        context,
        'Failed to update heritage content: $e',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredHeritage;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText:
                    'Search heritage content...',
                    prefixIcon:
                    const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius:
                      BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FloatingActionButton(
                backgroundColor: primaryBlue,
                foregroundColor: Colors.white,
                onPressed: _openAddDialog,
                child: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(
            child:
            CircularProgressIndicator(),
          )
              : items.isEmpty
              ? const Center(
            child: Text(
              'No heritage content found.',
            ),
          )
              : RefreshIndicator(
            onRefresh: _loadHeritage,
            child: ListView.builder(
              padding:
              const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                20,
              ),
              itemCount: items.length,
              itemBuilder:
                  (context, index) {
                final item =
                items[index];

                return _HeritageCard(
                  item: item,
                  onEdit: () =>
                      _openEditDialog(item),
                  onToggle: () =>
                      _toggleActive(item),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _HeritageCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  const _HeritageCard({
    required this.item,
    required this.onEdit,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final place =
    item['places'];

    final placeName =
    place is Map
        ? place['name']?.toString() ??
        'Unknown attraction'
        : 'Unknown attraction';

    final title =
        item['heritage_title']?.toString() ??
            '';

    final description =
        item['heritage_description']
            ?.toString() ??
            '';

    final builtYear =
    item['built_year']?.toString();

    final isActive =
        item['is_active'] == true;

    return Card(
      margin:
      const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight:
                      FontWeight.bold,
                      color: navy,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') {
                      onEdit();
                    } else {
                      onToggle();
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'edit',
                      child: Text('Edit'),
                    ),
                    PopupMenuItem(
                      value: 'toggle',
                      child:
                      Text('Activate / Deactivate'),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 8),

            Text(
              placeName,
              style: const TextStyle(
                color: primaryBlue,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 8),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (builtYear != null &&
                    builtYear.isNotEmpty)
                  _InfoChip(
                    icon: Icons.history,
                    text:
                    'Built $builtYear',
                  ),
                _InfoChip(
                  icon: Icons.account_balance,
                  text: 'Heritage',
                ),
              ],
            ),

            const SizedBox(height: 10),

            Text(
              description,
              maxLines: 3,
              overflow:
              TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.black54,
              ),
            ),

            const SizedBox(height: 10),

            Text(
              isActive
                  ? 'Active'
                  : 'Inactive',
              style: TextStyle(
                color: isActive
                    ? Colors.green
                    : Colors.red,
                fontWeight:
                FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// HERITAGE FORM
// ============================================================

class HeritageFormDialog extends StatefulWidget {
  final Map<String, dynamic>? heritage;

  const HeritageFormDialog({
    super.key,
    this.heritage,
  });

  @override
  State<HeritageFormDialog> createState() =>
      _HeritageFormDialogState();
}

class _HeritageFormDialogState
    extends State<HeritageFormDialog> {
  final SupabaseClient _supabase = DatabaseLink.client;

  final _formKey = GlobalKey<FormState>();

  final TextEditingController
  _recognitionLabelController =
  TextEditingController();

  final TextEditingController
  _heritageTitleController =
  TextEditingController();

  final TextEditingController
  _heritageDescriptionController =
  TextEditingController();

  final TextEditingController
  _builtYearController =
  TextEditingController();

  final TextEditingController
  _culturalSignificanceController =
  TextEditingController();

  List<Map<String, dynamic>> _places = [];

  String? _selectedPlaceId;
  String? _existingHeritageId;

  bool _isLoadingPlaces = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    _loadPlaces();

    if (widget.heritage != null) {
      final item = widget.heritage!;

      _selectedPlaceId =
          item['place_id']?.toString();

      _existingHeritageId =
          item['id']?.toString();

      _recognitionLabelController.text =
          item['recognition_label']
              ?.toString() ??
              '';

      _heritageTitleController.text =
          item['heritage_title']
              ?.toString() ??
              '';

      _heritageDescriptionController.text =
          item['heritage_description']
              ?.toString() ??
              '';

      _builtYearController.text =
          item['built_year']
              ?.toString() ??
              '';

      _culturalSignificanceController.text =
          item['cultural_significance']
              ?.toString() ??
              '';
    }
  }

  @override
  void dispose() {
    _recognitionLabelController.dispose();
    _heritageTitleController.dispose();
    _heritageDescriptionController.dispose();
    _builtYearController.dispose();
    _culturalSignificanceController.dispose();

    super.dispose();
  }

  Future<void> _loadPlaces() async {
    try {
      final response = await _supabase
          .from('places')
          .select(
        'id, name, city, description',
      )
          .order(
        'name',
        ascending: true,
      );

      if (!mounted) return;

      setState(() {
        _places =
        List<Map<String, dynamic>>.from(
          response,
        );

        _isLoadingPlaces = false;
      });

      if (_selectedPlaceId != null) {
        await _onAttractionSelected(
          _selectedPlaceId,
        );
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingPlaces = false;
      });

      _showMessage(
        context,
        'Failed to load attractions: $e',
        isError: true,
      );
    }
  }

  Future<void> _onAttractionSelected(
      String? placeId,
      ) async {
    if (placeId == null || _isSaving) {
      return;
    }

    setState(() {
      _selectedPlaceId = placeId;
    });

    try {
      final historyResponse =
      await _supabase
          .from('historical_places')
          .select(
        'id, place_id, recognition_label, '
            'heritage_title, heritage_description, '
            'built_year, cultural_significance',
      )
          .eq('place_id', placeId)
          .maybeSingle();

      if (!mounted) return;

      if (historyResponse != null) {
        _existingHeritageId =
            historyResponse['id']?.toString();

        _recognitionLabelController.text =
            historyResponse[
            'recognition_label']
                ?.toString() ??
                '';

        _heritageTitleController.text =
            historyResponse[
            'heritage_title']
                ?.toString() ??
                '';

        _heritageDescriptionController
            .text =
            historyResponse[
            'heritage_description']
                ?.toString() ??
                '';

        _builtYearController.text =
            historyResponse['built_year']
                ?.toString() ??
                '';

        _culturalSignificanceController
            .text =
            historyResponse[
            'cultural_significance']
                ?.toString() ??
                '';

        return;
      }

      final placeResponse =
      await _supabase
          .from('places')
          .select(
        'id, name, city, description',
      )
          .eq('id', placeId)
          .maybeSingle();

      if (!mounted ||
          placeResponse == null) {
        return;
      }

      _existingHeritageId = null;

      final name =
          placeResponse['name']
              ?.toString() ??
              '';

      final description =
          placeResponse['description']
              ?.toString() ??
              '';

      _recognitionLabelController.text =
          name;

      _heritageTitleController.text =
      name.isEmpty
          ? ''
          : '$name Heritage';

      _heritageDescriptionController
          .text = description;

      _builtYearController.clear();

      _culturalSignificanceController
          .clear();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        context,
        'Failed to load attraction information: $e',
        isError: true,
      );
    }
  }

  String? _validatePlace(String? value) {
    if (value == null ||
        value.trim().isEmpty) {
      return 'Attraction is required.';
    }

    return null;
  }

  String? _validateRecognitionLabel(
      String? value,
      ) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Recognition label is required.';
    }

    if (text.length < 3) {
      return 'Recognition label must be at least 3 characters.';
    }

    return null;
  }

  String? _validateHeritageTitle(
      String? value,
      ) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Heritage title is required.';
    }

    if (text.length < 3) {
      return 'Heritage title must be at least 3 characters.';
    }

    return null;
  }

  String? _validateHeritageDescription(
      String? value,
      ) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Heritage description is required.';
    }

    if (text.length < 20) {
      return 'Heritage description must be at least 20 characters.';
    }

    return null;
  }

  String? _validateBuiltYear(
      String? value,
      ) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Built year is required.';
    }

    final year = int.tryParse(text);

    if (year == null) {
      return 'Enter a valid year.';
    }

    final currentYear =
        DateTime.now().year;

    if (year < 1 ||
        year > currentYear) {
      return 'Enter a valid historical year.';
    }

    return null;
  }

  String? _validateCulturalSignificance(
      String? value,
      ) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Cultural significance is required.';
    }

    if (text.length < 20) {
      return 'Cultural significance must be at least 20 characters.';
    }

    return null;
  }

  Future<void> _saveHeritage() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedPlaceId == null) {
      _showMessage(
        context,
        'Please select an attraction.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final data = <String, dynamic>{
        'place_id':
        _selectedPlaceId,

        'recognition_label':
        _recognitionLabelController
            .text
            .trim(),

        'heritage_title':
        _heritageTitleController
            .text
            .trim(),

        'heritage_description':
        _heritageDescriptionController
            .text
            .trim(),

        'built_year':
        int.parse(
          _builtYearController.text.trim(),
        ),

        'cultural_significance':
        _culturalSignificanceController
            .text
            .trim(),
      };

      if (_existingHeritageId != null) {
        await _supabase
            .from('historical_places')
            .update(data)
            .eq(
          'id',
          _existingHeritageId!,
        );
      } else {
        data['is_active'] = true;

        await _supabase
            .from('historical_places')
            .insert(data);
      }

      if (!mounted) return;

      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _showMessage(
        context,
        'Failed to save heritage content: $e',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ResponsiveDialog(
      title: widget.heritage != null
          ? 'Edit Heritage Content'
          : 'Add Heritage Content',
      onClose: _isSaving
          ? null
          : () => Navigator.pop(context),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    if (_isLoadingPlaces)
                      const Padding(
                        padding:
                        EdgeInsets.all(20),
                        child:
                        CircularProgressIndicator(),
                      )
                    else
                      DropdownButtonFormField<String>(
                        initialValue:
                        _selectedPlaceId,
                        isExpanded: true,
                        onChanged: _isSaving
                            ? null
                            : _onAttractionSelected,
                        validator: _validatePlace,
                        decoration:
                        _inputDecoration(
                          'Attraction *',
                          Icons.place,
                        ),
                        items: _places.map((place) {
                          final id =
                          place['id']
                              .toString();

                          final name =
                              place['name']
                                  ?.toString() ??
                                  'Unnamed';

                          final city =
                              place['city']
                                  ?.toString() ??
                                  '';

                          return DropdownMenuItem<
                              String>(
                            value: id,
                            child: Text(
                              city.isEmpty
                                  ? name
                                  : '$name — $city',
                              overflow:
                              TextOverflow
                                  .ellipsis,
                            ),
                          );
                        }).toList(),
                      ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _recognitionLabelController,
                      enabled: !_isSaving,
                      validator:
                      _validateRecognitionLabel,
                      decoration:
                      _inputDecoration(
                        'Recognition Label *',
                        Icons.label_outline,
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _heritageTitleController,
                      enabled: !_isSaving,
                      validator:
                      _validateHeritageTitle,
                      decoration:
                      _inputDecoration(
                        'Heritage Title *',
                        Icons.title,
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _heritageDescriptionController,
                      enabled: !_isSaving,
                      validator:
                      _validateHeritageDescription,
                      maxLines: 5,
                      maxLength: 2000,
                      decoration:
                      _inputDecoration(
                        'Heritage Description *',
                        Icons.description_outlined,
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _builtYearController,
                      enabled: !_isSaving,
                      validator:
                      _validateBuiltYear,
                      keyboardType:
                      TextInputType.number,
                      decoration:
                      _inputDecoration(
                        'Built Year *',
                        Icons.calendar_today,
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _culturalSignificanceController,
                      enabled: !_isSaving,
                      validator:
                      _validateCulturalSignificance,
                      maxLines: 5,
                      maxLength: 2000,
                      decoration:
                      _inputDecoration(
                        'Cultural Significance *',
                        Icons.account_balance,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            _DialogActions(
              isSaving: _isSaving,
              onCancel: () =>
                  Navigator.pop(context),
              onSave: _saveHeritage,
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// EVENTS
// ============================================================

class ManageEventsTab extends StatefulWidget {
  const ManageEventsTab({super.key});

  @override
  State<ManageEventsTab> createState() =>
      _ManageEventsTabState();
}

class _ManageEventsTabState
    extends State<ManageEventsTab> {
  final SupabaseClient _supabase = DatabaseLink.client;

  final TextEditingController _searchController =
  TextEditingController();

  List<Map<String, dynamic>> _events = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();

    _searchController.addListener(() {
      setState(() {});
    });

    _loadEvents();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadEvents() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final response = await _supabase
          .from('events')
          .select()
          .order(
        'created_at',
        ascending: false,
      );

      if (!mounted) return;

      setState(() {
        _events =
        List<Map<String, dynamic>>.from(
          response,
        );

        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage(
        context,
        'Failed to load events: $e',
        isError: true,
      );
    }
  }

  List<Map<String, dynamic>> get _filteredEvents {
    final query =
    _searchController.text.trim().toLowerCase();

    if (query.isEmpty) {
      return _events;
    }

    return _events.where((event) {
      final title =
          event['title']?.toString().toLowerCase() ??
              '';

      final category =
          event['category']
              ?.toString()
              .toLowerCase() ??
              '';

      final location =
          event['location']
              ?.toString()
              .toLowerCase() ??
              '';

      return title.contains(query) ||
          category.contains(query) ||
          location.contains(query);
    }).toList();
  }

  Future<void> _openAddDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) =>
      const EventFormDialog(),
    );

    if (result == true) {
      _loadEvents();
    }
  }

  Future<void> _openEditDialog(
      Map<String, dynamic> event,
      ) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) =>
          EventFormDialog(
            event: event,
          ),
    );

    if (result == true) {
      _loadEvents();
    }
  }

  Future<void> _toggleActive(
      Map<String, dynamic> event,
      ) async {
    final currentStatus =
        event['active'] == true;

    try {
      await _supabase
          .from('events')
          .update({
        'active': !currentStatus,
      })
          .eq('id', event['id']);

      _loadEvents();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        context,
        'Failed to update event: $e',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final events = _filteredEvents;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText:
                    'Search events...',
                    prefixIcon:
                    const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius:
                      BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FloatingActionButton(
                backgroundColor: primaryBlue,
                foregroundColor: Colors.white,
                onPressed: _openAddDialog,
                child: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(
            child:
            CircularProgressIndicator(),
          )
              : events.isEmpty
              ? const Center(
            child: Text(
              'No events found.',
            ),
          )
              : RefreshIndicator(
            onRefresh: _loadEvents,
            child: ListView.builder(
              padding:
              const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                20,
              ),
              itemCount: events.length,
              itemBuilder:
                  (context, index) {
                final event =
                events[index];

                return _EventCard(
                  event: event,
                  onEdit: () =>
                      _openEditDialog(event),
                  onToggle: () =>
                      _toggleActive(event),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _EventCard extends StatelessWidget {
  final Map<String, dynamic> event;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  const _EventCard({
    required this.event,
    required this.onEdit,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final title =
        event['title']?.toString() ??
            'Untitled Event';

    final category =
        event['category']?.toString() ??
            '';

    final date =
        event['date_text']?.toString() ??
            '';

    final time =
        event['time_text']?.toString() ??
            '';

    final duration =
        event['duration_text']?.toString() ??
            '';

    final location =
        event['location']?.toString() ??
            '';

    final description =
        event['description']?.toString() ??
            '';

    final active =
        event['active'] == true;

    return Card(
      margin:
      const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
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
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight:
                      FontWeight.bold,
                      color: navy,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') {
                      onEdit();
                    } else {
                      onToggle();
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'edit',
                      child: Text('Edit'),
                    ),
                    PopupMenuItem(
                      value: 'toggle',
                      child:
                      Text('Activate / Deactivate'),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 8),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _InfoChip(
                  icon: Icons.category_outlined,
                  text: category,
                ),
                _InfoChip(
                  icon: Icons.calendar_today,
                  text: date,
                ),
                _InfoChip(
                  icon: Icons.access_time,
                  text: time,
                ),
                _InfoChip(
                  icon: Icons.timer_outlined,
                  text: duration,
                ),
              ],
            ),

            const SizedBox(height: 10),

            Row(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 20,
                  color: primaryBlue,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(location),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Text(
              description,
              maxLines: 3,
              overflow:
              TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.black54,
              ),
            ),

            const SizedBox(height: 10),

            Text(
              active
                  ? 'Active'
                  : 'Inactive',
              style: TextStyle(
                color: active
                    ? Colors.green
                    : Colors.red,
                fontWeight:
                FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// EVENT FORM
// ============================================================

class EventFormDialog extends StatefulWidget {
  final Map<String, dynamic>? event;

  const EventFormDialog({
    super.key,
    this.event,
  });

  @override
  State<EventFormDialog> createState() =>
      _EventFormDialogState();
}

class _EventFormDialogState
    extends State<EventFormDialog> {
  final SupabaseClient _supabase = DatabaseLink.client;

  final _formKey = GlobalKey<FormState>();

  final TextEditingController _titleController =
  TextEditingController();

  final TextEditingController _dateController =
  TextEditingController();

  final TextEditingController _timeController =
  TextEditingController();

  final TextEditingController
  _durationController =
  TextEditingController();

  final TextEditingController
  _locationController =
  TextEditingController();

  final TextEditingController
  _descriptionController =
  TextEditingController();

  final TextEditingController _aboutController =
  TextEditingController();

  final TextEditingController _tipController =
  TextEditingController();

  String _selectedCategory =
      eventCategories.first;

  bool _isSaving = false;

  bool get _isEditing =>
      widget.event != null;

  @override
  void initState() {
    super.initState();

    if (_isEditing) {
      final event = widget.event!;

      _titleController.text =
          event['title']?.toString() ?? '';

      _dateController.text =
          event['date_text']?.toString() ?? '';

      _timeController.text =
          event['time_text']?.toString() ?? '';

      _durationController.text =
          event['duration_text']
              ?.toString() ??
              '';

      _locationController.text =
          event['location']?.toString() ?? '';

      _descriptionController.text =
          event['description']
              ?.toString() ??
              '';

      _aboutController.text =
          event['about']?.toString() ?? '';

      _tipController.text =
          event['tip']?.toString() ?? '';

      final category =
      event['category']?.toString();

      if (category != null &&
          eventCategories.contains(category)) {
        _selectedCategory = category;
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _dateController.dispose();
    _timeController.dispose();
    _durationController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    _aboutController.dispose();
    _tipController.dispose();

    super.dispose();
  }

  String? _validateTitle(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Event title is required.';
    }

    if (text.length < 3) {
      return 'Event title must be at least 3 characters.';
    }

    if (text.length > 150) {
      return 'Event title must not exceed 150 characters.';
    }

    return null;
  }

  String? _validateCategory(
      String? value,
      ) {
    if (value == null ||
        value.trim().isEmpty) {
      return 'Category is required.';
    }

    return null;
  }

  String? _validateDate(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Event date is required.';
    }

    try {
      final parts = text.split('/');

      if (parts.length != 3) {
        return 'Invalid date.';
      }

      final day = int.parse(parts[0]);
      final month = int.parse(parts[1]);
      final year = int.parse(parts[2]);

      final selectedDate = DateTime(
        year,
        month,
        day,
      );

      final now = DateTime.now();

      final today = DateTime(
        now.year,
        now.month,
        now.day,
      );

      if (selectedDate.isBefore(today)) {
        return 'Event date cannot be in the past.';
      }

      return null;
    } catch (_) {
      return 'Invalid date.';
    }
  }

  String? _validateTime(String? value) {
    if (value == null ||
        value.trim().isEmpty) {
      return 'Event time is required.';
    }

    return null;
  }

  String? _validateDuration(
      String? value,
      ) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Duration is required.';
    }

    if (text.length < 2) {
      return 'Enter a valid duration.';
    }

    return null;
  }

  String? _validateLocation(
      String? value,
      ) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Location is required.';
    }

    if (text.length < 3) {
      return 'Location must be at least 3 characters.';
    }

    return null;
  }

  String? _validateDescription(
      String? value,
      ) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Description is required.';
    }

    if (text.length < 20) {
      return 'Description must be at least 20 characters.';
    }

    return null;
  }

  String? _validateAbout(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'About information is required.';
    }

    if (text.length < 20) {
      return 'About information must be at least 20 characters.';
    }

    return null;
  }

  String? _validateTip(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Tip is required.';
    }

    if (text.length < 5) {
      return 'Tip must be at least 5 characters.';
    }

    return null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    final picked = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: today,
      lastDate: DateTime(
        now.year + 10,
        12,
        31,
      ),
    );

    if (picked == null) {
      return;
    }

    if (!mounted) return;

    _dateController.text =
    '${picked.day.toString().padLeft(2, '0')}/'
        '${picked.month.toString().padLeft(2, '0')}/'
        '${picked.year}';

    setState(() {});
  }

  Future<void> _pickTime() async {
    final picked =
    await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );

    if (picked == null) {
      return;
    }

    if (!mounted) return;

    _timeController.text =
        picked.format(context);

    setState(() {});
  }

  String _generateEventId() {
    return DateTime.now()
        .millisecondsSinceEpoch
        .toString();
  }

  Future<void> _saveEvent() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final data = <String, dynamic>{
        'title':
        _titleController.text.trim(),

        'category':
        _selectedCategory,

        'date_text':
        _dateController.text.trim(),

        'time_text':
        _timeController.text.trim(),

        'duration_text':
        _durationController.text.trim(),

        'location':
        _locationController.text.trim(),

        'description':
        _descriptionController.text.trim(),

        'about':
        _aboutController.text.trim(),

        'tip':
        _tipController.text.trim(),
      };

      if (_isEditing) {
        await _supabase
            .from('events')
            .update(data)
            .eq(
          'id',
          widget.event!['id'],
        );
      } else {
        data['id'] =
            _generateEventId();

        data['active'] = true;

        await _supabase
            .from('events')
            .insert(data);
      }

      if (!mounted) return;

      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _showMessage(
        context,
        'Failed to save event: $e',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ResponsiveDialog(
      title: _isEditing
          ? 'Edit Event'
          : 'Add Event',
      onClose: _isSaving
          ? null
          : () => Navigator.pop(context),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    TextFormField(
                      controller:
                      _titleController,
                      enabled: !_isSaving,
                      validator:
                      _validateTitle,
                      decoration:
                      _inputDecoration(
                        'Event Title *',
                        Icons.event,
                      ),
                    ),

                    const SizedBox(height: 16),

                    DropdownButtonFormField<String>(
                      initialValue:
                      _selectedCategory,
                      isExpanded: true,
                      onChanged: _isSaving
                          ? null
                          : (value) {
                        if (value == null) {
                          return;
                        }

                        setState(() {
                          _selectedCategory =
                              value;
                        });
                      },
                      validator:
                      _validateCategory,
                      decoration:
                      _inputDecoration(
                        'Category *',
                        Icons.category_outlined,
                      ),
                      items:
                      eventCategories.map(
                            (category) {
                          return DropdownMenuItem<
                              String>(
                            value: category,
                            child: Text(
                              category,
                              overflow:
                              TextOverflow
                                  .ellipsis,
                            ),
                          );
                        },
                      ).toList(),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _dateController,
                      readOnly: true,
                      enabled: !_isSaving,
                      validator:
                      _validateDate,
                      onTap: _pickDate,
                      decoration:
                      _inputDecoration(
                        'Date *',
                        Icons.calendar_today,
                        suffixIcon:
                        const Icon(
                          Icons.calendar_month,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _timeController,
                      readOnly: true,
                      enabled: !_isSaving,
                      validator:
                      _validateTime,
                      onTap: _pickTime,
                      decoration:
                      _inputDecoration(
                        'Time *',
                        Icons.access_time,
                        suffixIcon:
                        const Icon(
                          Icons.schedule,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _durationController,
                      enabled: !_isSaving,
                      validator:
                      _validateDuration,
                      decoration:
                      _inputDecoration(
                        'Duration *',
                        Icons.timer_outlined,
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _locationController,
                      enabled: !_isSaving,
                      validator:
                      _validateLocation,
                      decoration:
                      _inputDecoration(
                        'Location *',
                        Icons.location_on_outlined,
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _descriptionController,
                      enabled: !_isSaving,
                      validator:
                      _validateDescription,
                      maxLines: 5,
                      maxLength: 2000,
                      decoration:
                      _inputDecoration(
                        'Description *',
                        Icons.description_outlined,
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _aboutController,
                      enabled: !_isSaving,
                      validator:
                      _validateAbout,
                      maxLines: 5,
                      maxLength: 2000,
                      decoration:
                      _inputDecoration(
                        'About *',
                        Icons.info_outline,
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _tipController,
                      enabled: !_isSaving,
                      validator:
                      _validateTip,
                      maxLines: 4,
                      maxLength: 1000,
                      decoration:
                      _inputDecoration(
                        'Tip *',
                        Icons.lightbulb_outline,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            _DialogActions(
              isSaving: _isSaving,
              onCancel: () =>
                  Navigator.pop(context),
              onSave: _saveEvent,
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// RESPONSIVE DIALOG
// ============================================================

class _ResponsiveDialog extends StatelessWidget {
  final String title;
  final Widget child;
  final VoidCallback? onClose;

  const _ResponsiveDialog({
    required this.title,
    required this.child,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final screenSize =
    MediaQuery.sizeOf(context);

    final width =
    screenSize.width >= 600
        ? 560.0
        : screenSize.width - 24;

    final maxHeight =
        screenSize.height * 0.90;

    return Dialog(
      insetPadding:
      const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 20,
      ),
      shape: RoundedRectangleBorder(
        borderRadius:
        BorderRadius.circular(18),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: width,
          maxHeight: maxHeight,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                20,
                16,
                12,
                12,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow:
                      TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight:
                        FontWeight.bold,
                        color: navy,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: IconButton(
                      onPressed: onClose,
                      icon: const Icon(
                        Icons.close,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// DIALOG ACTIONS
// ============================================================
class _DialogActions extends StatelessWidget {
  final bool isSaving;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  const _DialogActions({
    required this.isSaving,
    required this.onCancel,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20,
      ),
      child: Wrap(
        alignment: WrapAlignment.end,
        spacing: 10,
        runSpacing: 8,
        children: [
          OutlinedButton(
            onPressed: isSaving ? null : onCancel,
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: isSaving ? null : onSave,
            icon: isSaving
                ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
              ),
            )
                : const Icon(Icons.save),
            label: Text(
              isSaving ? 'Saving...' : 'Save',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryBlue,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// COMMON UI
// ============================================================

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoChip({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: primaryBlue.withOpacity(0.08),
        borderRadius:
        BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 15,
            color: primaryBlue,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              overflow:
              TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: navy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

InputDecoration _inputDecoration(
    String label,
    IconData icon, {
      String? helperText,
      Widget? suffixIcon,
    }) {
  return InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon),
    suffixIcon: suffixIcon,
    helperText: helperText,
    alignLabelWithHint: true,
    filled: true,
    fillColor: Colors.grey.shade50,
    border: OutlineInputBorder(
      borderRadius:
      BorderRadius.circular(12),
    ),
    enabledBorder:
    OutlineInputBorder(
      borderRadius:
      BorderRadius.circular(12),
      borderSide: BorderSide(
        color: Colors.grey.shade300,
      ),
    ),
    focusedBorder:
    OutlineInputBorder(
      borderRadius:
      BorderRadius.circular(12),
      borderSide: const BorderSide(
        color: primaryBlue,
        width: 2,
      ),
    ),
  );
}

double? _toDouble(dynamic value) {
  if (value == null) {
    return null;
  }

  if (value is num) {
    return value.toDouble();
  }

  return double.tryParse(
    value.toString(),
  );
}

String _formatNumber(dynamic value) {
  final number = _toDouble(value);

  if (number == null) {
    return '0.00';
  }

  return number.toStringAsFixed(2);
}

void _showMessage(
    BuildContext context,
    String message, {
      bool isError = false,
    }) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
        isError ? Colors.red : Colors.green,
      ),
    );
}