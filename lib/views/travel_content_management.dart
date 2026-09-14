import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/interest_trip_page.dart';
import '../database/database_link.dart';

// ============================================================
// THEME
// ============================================================

const Color deepBlue = Color(0xFF064A86);
const Color navy = Color(0xFF102257);
const Color primaryBlue = Color(0xFF2E7CF6);
const Color yellow = Color(0xFFFFB51B);


// ============================================================
// EVENT CATEGORIES
// ============================================================

const List<String> eventCategories = [
  'Festivals & Celebrations',
  'Heritage Activities',
  'Workshops & Experiences',
  'Arts & Exhibitions',
  'Performances & Shows',
  'Sports & Activities',
];

// ============================================================
// ATTRACTION IMAGE STORAGE
// ============================================================

const String placeImagesBucket = 'place-images';
const String placeImagesFolder = 'penang';

// ============================================================
// MAIN TRAVEL CONTENT MENU
// ============================================================
class TravelContentMenuScreen extends StatefulWidget {
  const TravelContentMenuScreen({super.key});

  @override
  State<TravelContentMenuScreen> createState() =>
      _TravelContentMenuScreenState();
}

class _TravelContentMenuScreenState
    extends State<TravelContentMenuScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();

    _tabController = TabController(
      length: 4,
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,

      appBar: AppBar(
        backgroundColor: deepBlue,
        foregroundColor: Colors.white,

        title: const Text(
          'Tourism Content Management',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),

        bottom: TabBar(
          controller: _tabController,
          indicatorColor: yellow,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,

          tabs: const [
            Tab(
              icon: Icon(
                Icons.place_outlined,
              ),
              text: 'Attractions',
            ),

            Tab(
              icon: Icon(
                Icons.account_balance_outlined,
              ),
              text: 'Heritage',
            ),

            Tab(
              icon: Icon(
                Icons.event_outlined,
              ),
              text: 'Events',
            ),

            Tab(
              icon: Icon(
                Icons.route_outlined,
              ),
              text: 'Itinerary',
            ),
          ],
        ),
      ),

      body: TabBarView(
        controller: _tabController,

        children: const [
          ManageAttractionsTab(),
          ManageHeritageTab(),
          ManageEventsTab(),
          ManageTourismTrailsTab(),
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
      if (mounted) {
        setState(() {});
      }
    });

    _loadPlaces();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPlaces() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final response = await _supabase
          .from('places')
          .select()
          .order(
        'name',
        ascending: true,
      );

      if (!mounted) return;

      setState(() {
        _places =
        List<Map<String, dynamic>>.from(response);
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
          place['description']
              ?.toString()
              .toLowerCase() ??
              '';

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
    final currentStatus =
        place['is_active'] == true;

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
              : places.isEmpty
              ? const Center(
            child: Text(
              'No attractions found.',
            ),
          )
              : RefreshIndicator(
            onRefresh: _loadPlaces,
            child: ListView.builder(
              padding:
              const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                20,
              ),
              itemCount: places.length,
              itemBuilder:
                  (context, index) {
                final place =
                places[index];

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

// ============================================================
// ATTRACTION CARD
// ============================================================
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
        place['name']?.toString() ??
            'Untitled Attraction';

    final city =
        place['city']?.toString() ?? '';

    final address =
        place['address']?.toString() ?? '';

    final description =
        place['description']?.toString() ?? '';

    final entryFee =
    _formatNumber(place['entry_fee']);

    final visitMinutes =
        place['average_visit_minutes']
            ?.toString() ??
            '0';

    final rating =
    _formatNumber(place['rating']);

    // ========================================================
    // LINK IMAGE_PATH TO SUPABASE STORAGE
    // ========================================================

    final String imagePath =
        place['image_path']?.toString().trim() ?? '';

    final String imageUrl = imagePath.isNotEmpty
        ? DatabaseLink.client.storage
        .from(placeImagesBucket)
        .getPublicUrl(imagePath)
        : '';

    final active =
        place['is_active'] == true;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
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
                ClipRRect(
                  borderRadius:
                  BorderRadius.circular(12),

                  child: imageUrl.isEmpty
                      ? Container(
                    width: 110,
                    height: 110,
                    color: Colors.grey.shade200,
                    child: const Icon(
                      Icons.image_not_supported_outlined,
                      color: Colors.grey,
                      size: 35,
                    ),
                  )
                      : Image.network(
                    imageUrl,
                    width: 110,
                    height: 110,
                    fit: BoxFit.cover,

                    loadingBuilder: (
                        BuildContext context,
                        Widget child,
                        ImageChunkEvent?
                        loadingProgress,
                        ) {
                      if (loadingProgress == null) {
                        return child;
                      }

                      return const SizedBox(
                        width: 110,
                        height: 110,
                        child: Center(
                          child:
                          CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        ),
                      );
                    },

                    errorBuilder: (
                        BuildContext context,
                        Object error,
                        StackTrace? stackTrace,
                        ) {
                      debugPrint(
                        'Failed to load attraction image',
                      );
                      debugPrint(
                        'Image path: $imagePath',
                      );
                      debugPrint(
                        'Image URL: $imageUrl',
                      );
                      debugPrint(
                        'Image error: $error',
                      );

                      return Container(
                        width: 110,
                        height: 110,
                        color: Colors.grey.shade200,
                        child: const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.grey,
                          size: 35,
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(width: 14),

                Expanded(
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
                              style:
                              const TextStyle(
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
                            itemBuilder: (_) =>
                            const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                              PopupMenuItem(
                                value: 'toggle',
                                child: Text(
                                  'Activate / Deactivate',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),

                      if (city.isNotEmpty)
                        Text(
                          city,
                          style:
                          const TextStyle(
                            color: primaryBlue,
                            fontWeight:
                            FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _InfoChip(
                  icon: Icons.payments_outlined,
                  text: 'RM $entryFee',
                ),
                _InfoChip(
                  icon: Icons.timer_outlined,
                  text: '$visitMinutes min',
                ),
                _InfoChip(
                  icon: Icons.star_outline,
                  text: rating,
                ),
              ],
            ),

            if (address.isNotEmpty) ...[
              const SizedBox(height: 12),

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
                    child: Text(address),
                  ),
                ],
              ),
            ],

            if (description.isNotEmpty) ...[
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
            ],

            const SizedBox(height: 10),

            Text(
              active ? 'Active' : 'Inactive',
              style: TextStyle(
                color: active
                    ? Colors.green
                    : Colors.red,
                fontWeight: FontWeight.bold,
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
  final SupabaseClient _supabase =
      DatabaseLink.client;

  final _formKey =
  GlobalKey<FormState>();

  final TextEditingController
  _nameController =
  TextEditingController();

  final TextEditingController
  _addressController =
  TextEditingController();

  final TextEditingController
  _cityController =
  TextEditingController();

  final TextEditingController
  _descriptionController =
  TextEditingController();

  final TextEditingController
  _entryFeeController =
  TextEditingController();

  final TextEditingController
  _visitMinutesController =
  TextEditingController();

  final TextEditingController
  _ratingController =
  TextEditingController();

  double? _latitude;
  double? _longitude;

  String? _currentImageUrl;

  Uint8List? _selectedImageBytes;
  String? _selectedImageName;

  bool _removeExistingImage = false;

  bool _isSaving = false;
  bool _isDetectingLocation = false;

  bool get _isEditing =>
      widget.place != null;

  @override
  void initState() {
    super.initState();

    if (_isEditing) {
      final place = widget.place!;

      _nameController.text =
          place['name']?.toString() ?? '';

      _addressController.text =
          place['address']?.toString() ?? '';

      _cityController.text =
          place['city']?.toString() ?? '';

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

      _latitude =
          _toDouble(place['latitude']);

      _longitude =
          _toDouble(place['longitude']);

      _currentImageUrl =
          place['image_url']?.toString();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _descriptionController.dispose();
    _entryFeeController.dispose();
    _visitMinutesController.dispose();
    _ratingController.dispose();

    super.dispose();
  }

  // ==========================================================
  // VALIDATION
  // ==========================================================

  String? _validateName(String? value) {
    final text =
        value?.trim() ?? '';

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
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Address is required.';
    }

    if (text.length < 5) {
      return 'Address must be at least 5 characters.';
    }

    return null;
  }

  String? _validateCity(String? value) {
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'City / area is required.';
    }

    if (text.length < 2) {
      return 'City / area is invalid.';
    }

    return null;
  }

  String? _validateDescription(
      String? value) {
    final text =
        value?.trim() ?? '';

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

  String? _validateEntryFee(
      String? value) {
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Entry fee is required.';
    }

    final number =
    double.tryParse(text);

    if (number == null) {
      return 'Enter a valid entry fee.';
    }

    if (number < 0) {
      return 'Entry fee cannot be negative.';
    }

    return null;
  }

  String? _validateVisitMinutes(
      String? value) {
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Visit duration is required.';
    }

    final number =
    int.tryParse(text);

    if (number == null ||
        number <= 0) {
      return 'Enter a valid duration.';
    }

    return null;
  }

  String? _validateRating(
      String? value) {
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Rating is required.';
    }

    final number =
    double.tryParse(text);

    if (number == null) {
      return 'Enter a valid rating.';
    }

    if (number < 0 || number > 5) {
      return 'Rating must be between 0 and 5.';
    }

    return null;
  }

  // ==========================================================
  // AUTO DETECT FROM NAME
  // ==========================================================

  Future<void> _autoDetectAddress() async {
    final name =
    _nameController.text.trim();

    if (name.isEmpty) {
      _showMessage(
        context,
        'Please enter the attraction name first.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isDetectingLocation = true;
    });

    try {
      final query =
          '$name, Penang, Malaysia';

      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/search',
        {
          'format': 'jsonv2',
          'q': query,
          'limit': '1',
          'addressdetails': '1',
        },
      );

      final response = await http.get(
        uri,
        headers: const {
          'User-Agent':
          'MalaysiaGO/1.0 (tourism content management)',
          'Accept-Language': 'en',
        },
      );

      if (response.statusCode != 200) {
        throw Exception(
          'Location service returned ${response.statusCode}.',
        );
      }

      final decoded =
      jsonDecode(response.body);

      if (decoded is! List ||
          decoded.isEmpty) {
        throw Exception(
          'No location was found for this attraction.',
        );
      }

      final result =
      Map<String, dynamic>.from(
        decoded.first,
      );

      final latitude =
      double.tryParse(
        result['lat']?.toString() ?? '',
      );

      final longitude =
      double.tryParse(
        result['lon']?.toString() ?? '',
      );

      if (latitude == null ||
          longitude == null) {
        throw Exception(
          'The detected location has invalid coordinates.',
        );
      }

      final addressData =
      result['address'];

      String detectedCity = '';

      if (addressData is Map) {
        detectedCity =
            addressData['city']
                ?.toString() ??
                addressData['town']
                    ?.toString() ??
                addressData['municipality']
                    ?.toString() ??
                addressData['suburb']
                    ?.toString() ??
                addressData['village']
                    ?.toString() ??
                '';
      }

      if (!mounted) return;

      setState(() {
        _addressController.text =
            result['display_name']
                ?.toString() ??
                '';

        _latitude = latitude;
        _longitude = longitude;

        if (detectedCity.isNotEmpty) {
          _cityController.text =
              detectedCity;
        }
      });

      _showMessage(
        context,
        'Location detected successfully. You can edit the address manually.',
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        context,
        'Could not detect attraction location: $e',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isDetectingLocation = false;
        });
      }
    }
  }

  // ==========================================================
  // USE CURRENT DEVICE LOCATION
  // ==========================================================

  Future<void> _useCurrentLocation() async {
    setState(() {
      _isDetectingLocation = true;
    });

    try {
      bool serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        if (!mounted) return;

        _showMessage(
          context,
          'Location services are disabled. Please enable location services on the device.',
          isError: true,
        );

        return;
      }

      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission ==
          LocationPermission.denied) {
        permission =
        await Geolocator.requestPermission();
      }

      if (permission ==
          LocationPermission.denied ||
          permission ==
              LocationPermission.deniedForever) {
        if (!mounted) return;

        _showMessage(
          context,
          'Location permission was not granted.',
          isError: true,
        );

        return;
      }

      final position =
      await Geolocator.getCurrentPosition(
        locationSettings:
        const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;

      setState(() {
        _latitude =
            position.latitude;

        _longitude =
            position.longitude;
      });

      await _reverseGeocode(
        position.latitude,
        position.longitude,
      );

      if (!mounted) return;

      _showMessage(
        context,
        'Current location detected successfully. You can edit the address manually.',
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        context,
        'Could not get current location: $e',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isDetectingLocation = false;
        });
      }
    }
  }

  // ==========================================================
  // REVERSE GEOCODE
  // ==========================================================

  Future<void> _reverseGeocode(
      double latitude,
      double longitude,
      ) async {
    final uri = Uri.https(
      'nominatim.openstreetmap.org',
      '/reverse',
      {
        'format': 'jsonv2',
        'lat': latitude.toString(),
        'lon': longitude.toString(),
        'zoom': '18',
        'addressdetails': '1',
      },
    );

    final response = await http.get(
      uri,
      headers: const {
        'User-Agent':
        'MalaysiaGO/1.0 (tourism content management)',
        'Accept-Language': 'en',
      },
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Reverse geocoding failed with status ${response.statusCode}.',
      );
    }

    final result =
    jsonDecode(response.body);

    if (result is! Map) {
      throw Exception(
        'Invalid reverse geocoding response.',
      );
    }

    final addressData =
    result['address'];

    String city = '';

    if (addressData is Map) {
      city =
          addressData['city']
              ?.toString() ??
              addressData['town']
                  ?.toString() ??
              addressData['municipality']
                  ?.toString() ??
              addressData['suburb']
                  ?.toString() ??
              addressData['village']
                  ?.toString() ??
              '';
    }

    if (!mounted) return;

    setState(() {
      final displayName =
      result['display_name']
          ?.toString();

      if (displayName != null &&
          displayName.isNotEmpty) {
        _addressController.text =
            displayName;
      }

      if (city.isNotEmpty) {
        _cityController.text = city;
      }
    });
  }

  // ==========================================================
  // PICK IMAGE
  // ==========================================================

  Future<void> _pickImage() async {
    try {
      final picker =
      ImagePicker();

      final pickedFile =
      await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );

      if (pickedFile == null) {
        return;
      }

      final bytes =
      await pickedFile.readAsBytes();

      if (!mounted) return;

      setState(() {
        _selectedImageBytes = bytes;
        _selectedImageName =
            pickedFile.name;
        _removeExistingImage = false;
      });
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        context,
        'Failed to select image: $e',
        isError: true,
      );
    }
  }

  // ==========================================================
  // UPLOAD IMAGE
  // ==========================================================
  Future<String?> _uploadImage() async {
    if (_selectedImageBytes == null) {
      return null;
    }

    final bytes = _selectedImageBytes!;

    final originalName =
        _selectedImageName ?? 'image.jpg';

    final extension =
    originalName.contains('.')
        ? originalName
        .split('.')
        .last
        .toLowerCase()
        : 'jpg';

    final fileName =
        '${DateTime.now().millisecondsSinceEpoch}.$extension';

    final storagePath =
        '$placeImagesFolder/$fileName';

    await _supabase.storage
        .from(placeImagesBucket)
        .uploadBinary(
      storagePath,
      bytes,
      fileOptions: const FileOptions(
        upsert: true,
      ),
    );

    return storagePath;
  }
  // ==========================================================
  // SAVE ATTRACTION
  // ==========================================================

  Future<void> _savePlace() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_latitude == null ||
        _longitude == null) {
      _showMessage(
        context,
        'Please use Auto Detect or Use Current Location to set a valid location.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final data =
      <String, dynamic>{
        'name':
        _nameController.text.trim(),

        'city':
        _cityController.text.trim(),

        'state':
        'Penang',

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

      // --------------------------------------------------------
      // IMAGE
      // --------------------------------------------------------
      final uploadedImagePath =
      await _uploadImage();

      if (uploadedImagePath != null) {
        data['image_path'] =
            uploadedImagePath;

        data['image_url'] =
            _supabase.storage
                .from(placeImagesBucket)
                .getPublicUrl(
              uploadedImagePath,
            );

        data['image_source'] =
            placeImagesBucket;
      } else if (_removeExistingImage) {
        data['image_path'] = null;
        data['image_url'] = null;
        data['image_source'] = null;
      }

      // --------------------------------------------------------
      // UPDATE EXISTING
      // --------------------------------------------------------

      if (_isEditing) {
        await _supabase
            .from('places')
            .update(data)
            .eq(
          'id',
          widget.place!['id'],
        );
      }

      // --------------------------------------------------------
      // INSERT NEW
      // --------------------------------------------------------

      else {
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

  // ==========================================================
  // LOCATION DISPLAY
  // ==========================================================

  Widget _buildLocationStatus() {
    final hasCoordinates =
        _latitude != null &&
            _longitude != null;

    return Container(
      width: double.infinity,
      padding:
      const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: hasCoordinates
            ? Colors.green.withOpacity(0.08)
            : Colors.orange.withOpacity(0.08),
        borderRadius:
        BorderRadius.circular(12),
        border: Border.all(
          color: hasCoordinates
              ? Colors.green.withOpacity(0.3)
              : Colors.orange.withOpacity(0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Icon(
            hasCoordinates
                ? Icons.check_circle_outline
                : Icons.location_searching,
            color: hasCoordinates
                ? Colors.green
                : Colors.orange,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  hasCoordinates
                      ? 'Location coordinates set'
                      : 'Location coordinates not set',
                  style:
                  const TextStyle(
                    fontWeight:
                    FontWeight.bold,
                    color: navy,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  hasCoordinates
                      ? 'Latitude: ${_latitude!.toStringAsFixed(6)}\nLongitude: ${_longitude!.toStringAsFixed(6)}'
                      : 'Use Auto Detect or Use Current Location.',
                  style:
                  const TextStyle(
                    fontSize: 12,
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return _ResponsiveDialog(
      title: _isEditing
          ? 'Edit Attraction'
          : 'Add Attraction',
      onClose: _isSaving
          ? null
          : () =>
          Navigator.pop(context),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child:
              SingleChildScrollView(
                padding:
                const EdgeInsets.all(20),
                child: Column(
                  children: [
                    // ------------------------------------------------
                    // NAME
                    // ------------------------------------------------

                    TextFormField(
                      controller:
                      _nameController,
                      enabled:
                      !_isSaving,
                      validator:
                      _validateName,
                      decoration:
                      _inputDecoration(
                        'Attraction Name *',
                        Icons.place_outlined,
                      ),
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    // ------------------------------------------------
                    // ADDRESS
                    // ------------------------------------------------

                    TextFormField(
                      controller:
                      _addressController,
                      enabled:
                      !_isSaving,
                      validator:
                      _validateAddress,
                      maxLines: 3,
                      decoration:
                      _inputDecoration(
                        'Address *',
                        Icons.location_on_outlined,
                        helperText:
                        'The detected address can be edited manually.',
                      ),
                    ),

                    const SizedBox(
                      height: 10,
                    ),

                    // ------------------------------------------------
                    // LOCATION BUTTONS
                    // ------------------------------------------------

                    Row(
                      children: [
                        Expanded(
                          child:
                          OutlinedButton.icon(
                            onPressed:
                            _isSaving ||
                                _isDetectingLocation
                                ? null
                                : _autoDetectAddress,
                            icon: _isDetectingLocation
                                ? const SizedBox(
                              width: 16,
                              height: 16,
                              child:
                              CircularProgressIndicator(
                                strokeWidth:
                                2,
                              ),
                            )
                                : const Icon(
                              Icons.search,
                            ),
                            label:
                            const Text(
                              'Auto Detect',
                            ),
                            style:
                            OutlinedButton
                                .styleFrom(
                              foregroundColor:
                              primaryBlue,
                            ),
                          ),
                        ),
                        const SizedBox(
                          width: 10,
                        ),
                        Expanded(
                          child:
                          OutlinedButton.icon(
                            onPressed:
                            _isSaving ||
                                _isDetectingLocation
                                ? null
                                : _useCurrentLocation,
                            icon:
                            const Icon(
                              Icons.my_location,
                            ),
                            label:
                            const Text(
                              'Current Location',
                              overflow:
                              TextOverflow
                                  .ellipsis,
                            ),
                            style:
                            OutlinedButton
                                .styleFrom(
                              foregroundColor:
                              deepBlue,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(
                      height: 12,
                    ),

                    _buildLocationStatus(),

                    const SizedBox(
                      height: 16,
                    ),

                    // ------------------------------------------------
                    // CITY
                    // ------------------------------------------------

                    TextFormField(
                      controller:
                      _cityController,
                      enabled:
                      !_isSaving,
                      validator:
                      _validateCity,
                      decoration:
                      _inputDecoration(
                        'City / Area *',
                        Icons.location_city_outlined,
                        helperText:
                        'Automatically detected city/area can also be edited.',
                      ),
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    // ------------------------------------------------
                    // DESCRIPTION
                    // ------------------------------------------------

                    TextFormField(
                      controller:
                      _descriptionController,
                      enabled:
                      !_isSaving,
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

                    const SizedBox(
                      height: 16,
                    ),

                    // ------------------------------------------------
                    // ENTRY FEE
                    // ------------------------------------------------

                    TextFormField(
                      controller:
                      _entryFeeController,
                      enabled:
                      !_isSaving,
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

                    const SizedBox(
                      height: 16,
                    ),

                    // ------------------------------------------------
                    // VISIT DURATION
                    // ------------------------------------------------

                    TextFormField(
                      controller:
                      _visitMinutesController,
                      enabled:
                      !_isSaving,
                      validator:
                      _validateVisitMinutes,
                      keyboardType:
                      TextInputType.number,
                      decoration:
                      _inputDecoration(
                        'Average Visit Duration (minutes) *',
                        Icons.timer_outlined,
                      ),
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    // ------------------------------------------------
                    // RATING
                    // ------------------------------------------------

                    TextFormField(
                      controller:
                      _ratingController,
                      enabled:
                      !_isSaving,
                      validator:
                      _validateRating,
                      keyboardType:
                      const TextInputType
                          .numberWithOptions(
                        decimal: true,
                      ),
                      decoration:
                      _inputDecoration(
                        'Rating (0 - 5) *',
                        Icons.star_outline,
                      ),
                    ),

                    const SizedBox(
                      height: 20,
                    ),

                    // ------------------------------------------------
                    // IMAGE
                    // ------------------------------------------------

                    Align(
                      alignment:
                      Alignment.centerLeft,
                      child: Text(
                        'Attraction Image',
                        style:
                        const TextStyle(
                          fontSize: 16,
                          fontWeight:
                          FontWeight.bold,
                          color: navy,
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 10,
                    ),

                    _buildImageSection(),
                  ],
                ),
              ),
            ),

            _DialogActions(
              isSaving: _isSaving,
              onCancel: () =>
                  Navigator.pop(context),
              onSave: _savePlace,
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // IMAGE SECTION
  // ==========================================================

  Widget _buildImageSection() {
    Widget imageWidget;

    if (_selectedImageBytes != null) {
      imageWidget =
          Image.memory(
            _selectedImageBytes!,
            fit: BoxFit.cover,
          );
    } else if (_currentImageUrl != null &&
        _currentImageUrl!.isNotEmpty &&
        !_removeExistingImage) {
      imageWidget =
          Image.network(
            _currentImageUrl!,
            fit: BoxFit.cover,
            errorBuilder:
                (_, __, ___) {
              return const Center(
                child: Icon(
                  Icons.broken_image_outlined,
                  size: 40,
                  color: Colors.grey,
                ),
              );
            },
          );
    } else {
      imageWidget =
      const Center(
        child: Icon(
          Icons.image_outlined,
          size: 40,
          color: Colors.grey,
        ),
      );
    }

    return Column(
      children: [
        ClipRRect(
          borderRadius:
          BorderRadius.circular(12),
          child: Container(
            width: double.infinity,
            height: 180,
            color: Colors.grey.shade100,
            child: imageWidget,
          ),
        ),

        const SizedBox(height: 10),

        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed:
              _isSaving
                  ? null
                  : _pickImage,
              icon:
              const Icon(Icons.image),
              label: Text(
                _selectedImageBytes != null
                    ? 'Change Image'
                    : 'Select Image',
              ),
            ),

            if ((_currentImageUrl != null &&
                _currentImageUrl!.isNotEmpty) ||
                _selectedImageBytes != null)
              OutlinedButton.icon(
                onPressed:
                _isSaving
                    ? null
                    : () {
                  setState(() {
                    _removeExistingImage =
                    true;
                    _selectedImageBytes =
                    null;
                    _selectedImageName =
                    null;
                  });
                },
                icon:
                const Icon(
                  Icons.delete_outline,
                ),
                label:
                const Text(
                  'Remove',
                ),
                style:
                OutlinedButton.styleFrom(
                  foregroundColor:
                  Colors.red,
                ),
              ),
          ],
        ),

        const SizedBox(height: 5),

        const Align(
          alignment:
          Alignment.centerLeft,
          child: Text(
            'Images are stored in the existing place-images/penang folder.',
            style: TextStyle(
              fontSize: 12,
              color: Colors.black54,
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// HERITAGE
// ============================================================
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
  final SupabaseClient _supabase =
      DatabaseLink.client;

  final TextEditingController _searchController =
  TextEditingController();

  List<Map<String, dynamic>> _heritage = [];

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();

    _searchController.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });

    _loadHeritage();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ==========================================================
  // LOAD HERITAGE
  // ==========================================================

  Future<void> _loadHeritage() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final response = await _supabase
          .from('heritage_themes')
          .select()
          .order(
        'theme_name',
        ascending: true,
      );

      if (!mounted) return;

      setState(() {
        _heritage =
        List<Map<String, dynamic>>.from(response);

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

  // ==========================================================
  // SEARCH
  // ==========================================================

  List<Map<String, dynamic>> get _filteredHeritage {
    final query =
    _searchController.text.trim().toLowerCase();

    if (query.isEmpty) {
      return _heritage;
    }

    return _heritage.where((item) {
      final themeName =
          item['theme_name']
              ?.toString()
              .toLowerCase() ??
              '';

      final description =
          item['description']
              ?.toString()
              .toLowerCase() ??
              '';

      return themeName.contains(query) ||
          description.contains(query);
    }).toList();
  }

  // ==========================================================
  // ADD
  // ==========================================================

  Future<void> _openAddDialog() async {
    final result =
    await showDialog<bool>(
      context: context,
      builder: (_) =>
      const HeritageFormDialog(),
    );

    if (result == true) {
      _loadHeritage();
    }
  }

  // ==========================================================
  // EDIT
  // ==========================================================

  Future<void> _openEditDialog(
      Map<String, dynamic> heritage,
      ) async {
    final result =
    await showDialog<bool>(
      context: context,
      builder: (_) =>
          HeritageFormDialog(
            heritage: heritage,
          ),
    );

    if (result == true) {
      _loadHeritage();
    }
  }

  // ==========================================================
  // DELETE
  // ==========================================================

  Future<void> _deleteHeritage(
      Map<String, dynamic> heritage,
      ) async {
    final themeName =
        heritage['theme_name']?.toString() ??
            'this heritage theme';

    final confirmed =
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Delete Heritage Content',
          ),
          content: Text(
            'Are you sure you want to delete "$themeName"?',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(
                    dialogContext,
                    false,
                  ),
              child:
              const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(
                    dialogContext,
                    true,
                  ),
              style:
              ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child:
              const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    try {
      await _supabase
          .from('heritage_themes')
          .delete()
          .eq(
        'id',
        heritage['id'],
      );

      if (!mounted) return;

      _showMessage(
        context,
        'Heritage content deleted successfully.',
      );

      _loadHeritage();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        context,
        'Failed to delete heritage content: $e',
        isError: true,
      );
    }
  }

  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final items =
        _filteredHeritage;

    return Column(
      children: [
        Padding(
          padding:
          const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller:
                  _searchController,
                  decoration:
                  InputDecoration(
                    hintText:
                    'Search heritage...',
                    prefixIcon:
                    const Icon(
                      Icons.search,
                    ),
                    filled: true,
                    fillColor:
                    Colors.white,
                    border:
                    OutlineInputBorder(
                      borderRadius:
                      BorderRadius.circular(
                        12,
                      ),
                      borderSide:
                      BorderSide.none,
                    ),
                  ),
                ),
              ),

              const SizedBox(
                width: 12,
              ),

              FloatingActionButton(
                backgroundColor:
                primaryBlue,
                foregroundColor:
                Colors.white,
                onPressed:
                _openAddDialog,
                child:
                const Icon(
                  Icons.add,
                ),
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
            onRefresh:
            _loadHeritage,
            child:
            ListView.builder(
              padding:
              const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                20,
              ),
              itemCount:
              items.length,
              itemBuilder:
                  (context, index) {
                final item =
                items[index];

                final themeName =
                    item['theme_name']
                        ?.toString() ??
                        'Untitled Heritage';

                final description =
                    item['description']
                        ?.toString() ??
                        '';

                return Card(
                  margin:
                  const EdgeInsets.only(
                    bottom: 12,
                  ),
                  child:
                  Padding(
                    padding:
                    const EdgeInsets.all(
                      16,
                    ),
                    child:
                    Column(
                      crossAxisAlignment:
                      CrossAxisAlignment
                          .start,
                      children: [
                        Row(
                          crossAxisAlignment:
                          CrossAxisAlignment
                              .start,
                          children: [
                            Expanded(
                              child:
                              Text(
                                themeName,
                                style:
                                const TextStyle(
                                  fontSize:
                                  18,
                                  fontWeight:
                                  FontWeight.bold,
                                  color:
                                  navy,
                                ),
                              ),
                            ),

                            PopupMenuButton<
                                String>(
                              onSelected:
                                  (value) {
                                if (value ==
                                    'edit') {
                                  _openEditDialog(
                                    item,
                                  );
                                } else if (value ==
                                    'delete') {
                                  _deleteHeritage(
                                    item,
                                  );
                                }
                              },
                              itemBuilder:
                                  (_) =>
                              const [
                                PopupMenuItem(
                                  value:
                                  'edit',
                                  child:
                                  Text(
                                    'Edit',
                                  ),
                                ),
                                PopupMenuItem(
                                  value:
                                  'delete',
                                  child:
                                  Text(
                                    'Delete',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),

                        if (description
                            .isNotEmpty) ...[
                          const SizedBox(
                            height: 10,
                          ),

                          Text(
                            description,
                            maxLines:
                            4,
                            overflow:
                            TextOverflow
                                .ellipsis,
                            style:
                            const TextStyle(
                              color:
                              Colors.black54,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
// ============================================================
// HERITAGE FORM
// ============================================================

class HeritageFormDialog
    extends StatefulWidget {
  final Map<String, dynamic>?
  heritage;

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
  final SupabaseClient _supabase =
      DatabaseLink.client;

  final _formKey =
  GlobalKey<FormState>();

  final TextEditingController
  _nameController =
  TextEditingController();

  final TextEditingController
  _locationController =
  TextEditingController();

  final TextEditingController
  _descriptionController =
  TextEditingController();

  bool _isSaving = false;

  bool get _isEditing =>
      widget.heritage != null;

  @override
  void initState() {
    super.initState();

    if (_isEditing) {
      final item =
      widget.heritage!;

      _nameController.text =
          item['name']?.toString() ??
              '';

      _locationController.text =
          item['location']?.toString() ??
              '';

      _descriptionController.text =
          item['description']
              ?.toString() ??
              '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();

    super.dispose();
  }

  String? _validateName(
      String? value,
      ) {
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Heritage name is required.';
    }

    if (text.length < 3) {
      return 'Name must be at least 3 characters.';
    }

    return null;
  }

  String? _validateLocation(
      String? value,
      ) {
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Location is required.';
    }

    return null;
  }

  String? _validateDescription(
      String? value,
      ) {
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Description is required.';
    }

    if (text.length < 20) {
      return 'Description must be at least 20 characters.';
    }

    return null;
  }

  Future<void> _saveHeritage() async {
    if (!_formKey.currentState!
        .validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final data =
      <String, dynamic>{
        'name':
        _nameController.text.trim(),
        'location':
        _locationController.text.trim(),
        'description':
        _descriptionController.text.trim(),
      };

      if (_isEditing) {
        await _supabase
            .from('heritage_themes')
            .update(data)
            .eq(
          'id',
          widget.heritage!['id'],
        );
      } else {
        data['active'] = true;

        await _supabase
            .from('heritage_themes')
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
      title: _isEditing
          ? 'Edit Heritage Content'
          : 'Add Heritage Content',
      onClose: _isSaving
          ? null
          : () =>
          Navigator.pop(context),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child:
              SingleChildScrollView(
                padding:
                const EdgeInsets.all(20),
                child: Column(
                  children: [
                    TextFormField(
                      controller:
                      _nameController,
                      enabled:
                      !_isSaving,
                      validator:
                      _validateName,
                      decoration:
                      _inputDecoration(
                        'Heritage Name *',
                        Icons.account_balance_outlined,
                      ),
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    TextFormField(
                      controller:
                      _locationController,
                      enabled:
                      !_isSaving,
                      validator:
                      _validateLocation,
                      decoration:
                      _inputDecoration(
                        'Location *',
                        Icons.location_on_outlined,
                      ),
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    TextFormField(
                      controller:
                      _descriptionController,
                      enabled:
                      !_isSaving,
                      validator:
                      _validateDescription,
                      maxLines: 7,
                      maxLength: 2000,
                      decoration:
                      _inputDecoration(
                        'Description *',
                        Icons.description_outlined,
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
              onSave:
              _saveHeritage,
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
  final SupabaseClient _supabase =
      DatabaseLink.client;

  final TextEditingController
  _searchController =
  TextEditingController();

  List<Map<String, dynamic>>
  _events = [];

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
      final response =
      await _supabase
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

  List<Map<String, dynamic>>
  get _filteredEvents {
    final query =
    _searchController.text
        .trim()
        .toLowerCase();

    if (query.isEmpty) {
      return _events;
    }

    return _events.where((event) {
      final title =
          event['title']
              ?.toString()
              .toLowerCase() ??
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
    final result =
    await showDialog<bool>(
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
    final result =
    await showDialog<bool>(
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
        'active':
        !currentStatus,
      })
          .eq(
        'id',
        event['id'],
      );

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
    final events =
        _filteredEvents;

    return Column(
      children: [
        Padding(
          padding:
          const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller:
                  _searchController,
                  decoration:
                  InputDecoration(
                    hintText:
                    'Search events...',
                    prefixIcon:
                    const Icon(
                      Icons.search,
                    ),
                    filled: true,
                    fillColor:
                    Colors.white,
                    border:
                    OutlineInputBorder(
                      borderRadius:
                      BorderRadius.circular(
                        12,
                      ),
                      borderSide:
                      BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(
                width: 12,
              ),
              FloatingActionButton(
                backgroundColor:
                primaryBlue,
                foregroundColor:
                Colors.white,
                onPressed:
                _openAddDialog,
                child:
                const Icon(Icons.add),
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
            onRefresh:
            _loadEvents,
            child:
            ListView.builder(
              padding:
              const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                20,
              ),
              itemCount:
              events.length,
              itemBuilder:
                  (context, index) {
                final event =
                events[index];

                return _EventCard(
                  event: event,
                  onEdit: () =>
                      _openEditDialog(
                        event,
                      ),
                  onToggle: () =>
                      _toggleActive(
                        event,
                      ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// EVENT CARD
// ============================================================

class _EventCard
    extends StatelessWidget {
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
        event['duration_text']
            ?.toString() ??
            '';

    final location =
        event['location']?.toString() ??
            '';

    final description =
        event['description']
            ?.toString() ??
            '';

    final active =
        event['active'] == true;

    return Card(
      margin:
      const EdgeInsets.only(
        bottom: 12,
      ),
      child: Padding(
        padding:
        const EdgeInsets.all(16),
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
                    style:
                    const TextStyle(
                      fontSize: 18,
                      fontWeight:
                      FontWeight.bold,
                      color: navy,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value ==
                        'edit') {
                      onEdit();
                    } else {
                      onToggle();
                    }
                  },
                  itemBuilder: (_) =>
                  const [
                    PopupMenuItem(
                      value: 'edit',
                      child:
                      Text('Edit'),
                    ),
                    PopupMenuItem(
                      value: 'toggle',
                      child: Text(
                        'Activate / Deactivate',
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(
              height: 8,
            ),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _InfoChip(
                  icon: Icons
                      .category_outlined,
                  text: category,
                ),
                _InfoChip(
                  icon: Icons
                      .calendar_today,
                  text: date,
                ),
                _InfoChip(
                  icon: Icons.access_time,
                  text: time,
                ),
                _InfoChip(
                  icon:
                  Icons.timer_outlined,
                  text: duration,
                ),
              ],
            ),

            const SizedBox(
              height: 10,
            ),

            Row(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons
                      .location_on_outlined,
                  size: 20,
                  color: primaryBlue,
                ),
                const SizedBox(
                  width: 6,
                ),
                Expanded(
                  child: Text(location),
                ),
              ],
            ),

            const SizedBox(
              height: 10,
            ),

            Text(
              description,
              maxLines: 3,
              overflow:
              TextOverflow.ellipsis,
              style:
              const TextStyle(
                color: Colors.black54,
              ),
            ),

            const SizedBox(
              height: 10,
            ),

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

class EventFormDialog
    extends StatefulWidget {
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
  final SupabaseClient _supabase =
      DatabaseLink.client;

  final _formKey =
  GlobalKey<FormState>();

  final TextEditingController
  _titleController =
  TextEditingController();

  final TextEditingController
  _dateController =
  TextEditingController();

  final TextEditingController
  _timeController =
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

  final TextEditingController
  _aboutController =
  TextEditingController();

  final TextEditingController
  _tipController =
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
      final event =
      widget.event!;

      _titleController.text =
          event['title']
              ?.toString() ??
              '';

      _dateController.text =
          event['date_text']
              ?.toString() ??
              '';

      _timeController.text =
          event['time_text']
              ?.toString() ??
              '';

      _durationController.text =
          event['duration_text']
              ?.toString() ??
              '';

      _locationController.text =
          event['location']
              ?.toString() ??
              '';

      _descriptionController.text =
          event['description']
              ?.toString() ??
              '';

      _aboutController.text =
          event['about']
              ?.toString() ??
              '';

      _tipController.text =
          event['tip']
              ?.toString() ??
              '';

      final category =
      event['category']
          ?.toString();

      if (category != null &&
          eventCategories
              .contains(category)) {
        _selectedCategory =
            category;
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

  String? _validateTitle(
      String? value) {
    final text =
        value?.trim() ?? '';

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
      String? value) {
    if (value == null ||
        value.trim().isEmpty) {
      return 'Category is required.';
    }

    return null;
  }

  String? _validateDate(
      String? value) {
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Event date is required.';
    }

    try {
      final parts =
      text.split('/');

      if (parts.length != 3) {
        return 'Invalid date.';
      }

      final day =
      int.parse(parts[0]);

      final month =
      int.parse(parts[1]);

      final year =
      int.parse(parts[2]);

      final selectedDate =
      DateTime(
        year,
        month,
        day,
      );

      final now =
      DateTime.now();

      final today =
      DateTime(
        now.year,
        now.month,
        now.day,
      );

      if (selectedDate
          .isBefore(today)) {
        return 'Event date cannot be in the past.';
      }

      return null;
    } catch (_) {
      return 'Invalid date.';
    }
  }

  String? _validateTime(
      String? value) {
    if (value == null ||
        value.trim().isEmpty) {
      return 'Event time is required.';
    }

    return null;
  }

  String? _validateDuration(
      String? value) {
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Duration is required.';
    }

    if (text.length < 2) {
      return 'Enter a valid duration.';
    }

    return null;
  }

  String? _validateLocation(
      String? value) {
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Location is required.';
    }

    if (text.length < 3) {
      return 'Location must be at least 3 characters.';
    }

    return null;
  }

  String? _validateDescription(
      String? value) {
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Description is required.';
    }

    if (text.length < 20) {
      return 'Description must be at least 20 characters.';
    }

    return null;
  }

  String? _validateAbout(
      String? value) {
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'About information is required.';
    }

    if (text.length < 20) {
      return 'About information must be at least 20 characters.';
    }

    return null;
  }

  String? _validateTip(
      String? value) {
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Tip is required.';
    }

    if (text.length < 5) {
      return 'Tip must be at least 5 characters.';
    }

    return null;
  }

  Future<void> _pickDate() async {
    final now =
    DateTime.now();

    final today =
    DateTime(
      now.year,
      now.month,
      now.day,
    );

    final picked =
    await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: today,
      lastDate:
      DateTime(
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
      initialTime:
      TimeOfDay.now(),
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
    if (!_formKey.currentState!
        .validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final data =
      <String, dynamic>{
        'title':
        _titleController.text
            .trim(),

        'category':
        _selectedCategory,

        'date_text':
        _dateController.text
            .trim(),

        'time_text':
        _timeController.text
            .trim(),

        'duration_text':
        _durationController.text
            .trim(),

        'location':
        _locationController.text
            .trim(),

        'description':
        _descriptionController.text
            .trim(),

        'about':
        _aboutController.text
            .trim(),

        'tip':
        _tipController.text
            .trim(),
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

      Navigator.of(context)
          .pop(true);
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
          : () =>
          Navigator.pop(context),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child:
              SingleChildScrollView(
                padding:
                const EdgeInsets.all(20),
                child: Column(
                  children: [
                    TextFormField(
                      controller:
                      _titleController,
                      enabled:
                      !_isSaving,
                      validator:
                      _validateTitle,
                      decoration:
                      _inputDecoration(
                        'Event Title *',
                        Icons.event,
                      ),
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    DropdownButtonFormField<
                        String>(
                      initialValue:
                      _selectedCategory,
                      isExpanded: true,
                      onChanged:
                      _isSaving
                          ? null
                          : (value) {
                        if (value ==
                            null) {
                          return;
                        }

                        setState(
                              () {
                            _selectedCategory =
                                value;
                          },
                        );
                      },
                      validator:
                      _validateCategory,
                      decoration:
                      _inputDecoration(
                        'Category *',
                        Icons
                            .category_outlined,
                      ),
                      items:
                      eventCategories
                          .map(
                            (category) {
                          return DropdownMenuItem<
                              String>(
                            value:
                            category,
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

                    const SizedBox(
                      height: 16,
                    ),

                    TextFormField(
                      controller:
                      _dateController,
                      readOnly: true,
                      enabled:
                      !_isSaving,
                      validator:
                      _validateDate,
                      onTap:
                      _pickDate,
                      decoration:
                      _inputDecoration(
                        'Date *',
                        Icons
                            .calendar_today,
                        suffixIcon:
                        const Icon(
                          Icons
                              .calendar_month,
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    TextFormField(
                      controller:
                      _timeController,
                      readOnly: true,
                      enabled:
                      !_isSaving,
                      validator:
                      _validateTime,
                      onTap:
                      _pickTime,
                      decoration:
                      _inputDecoration(
                        'Time *',
                        Icons
                            .access_time,
                        suffixIcon:
                        const Icon(
                          Icons.schedule,
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    TextFormField(
                      controller:
                      _durationController,
                      enabled:
                      !_isSaving,
                      validator:
                      _validateDuration,
                      decoration:
                      _inputDecoration(
                        'Duration *',
                        Icons
                            .timer_outlined,
                      ),
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    TextFormField(
                      controller:
                      _locationController,
                      enabled:
                      !_isSaving,
                      validator:
                      _validateLocation,
                      decoration:
                      _inputDecoration(
                        'Location *',
                        Icons
                            .location_on_outlined,
                      ),
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    TextFormField(
                      controller:
                      _descriptionController,
                      enabled:
                      !_isSaving,
                      validator:
                      _validateDescription,
                      maxLines: 5,
                      maxLength: 2000,
                      decoration:
                      _inputDecoration(
                        'Description *',
                        Icons
                            .description_outlined,
                      ),
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    TextFormField(
                      controller:
                      _aboutController,
                      enabled:
                      !_isSaving,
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

                    const SizedBox(
                      height: 16,
                    ),

                    TextFormField(
                      controller:
                      _tipController,
                      enabled:
                      !_isSaving,
                      validator:
                      _validateTip,
                      maxLines: 4,
                      maxLength: 1000,
                      decoration:
                      _inputDecoration(
                        'Tip *',
                        Icons
                            .lightbulb_outline,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            _DialogActions(
              isSaving: _isSaving,
              onCancel: () =>
                  Navigator.pop(
                    context,
                  ),
              onSave:
              _saveEvent,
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

class _ResponsiveDialog
    extends StatelessWidget {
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
      shape:
      RoundedRectangleBorder(
        borderRadius:
        BorderRadius.circular(18),
      ),
      child: ConstrainedBox(
        constraints:
        BoxConstraints(
          maxWidth: width,
          maxHeight: maxHeight,
        ),
        child: Column(
          children: [
            Padding(
              padding:
              const EdgeInsets.fromLTRB(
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
                      style:
                      const TextStyle(
                        fontSize: 20,
                        fontWeight:
                        FontWeight.bold,
                        color: navy,
                      ),
                    ),
                  ),
                  const SizedBox(
                    width: 8,
                  ),
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: IconButton(
                      onPressed:
                      onClose,
                      icon:
                      const Icon(
                        Icons.close,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(
              height: 1,
            ),
            Expanded(
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// DIALOG ACTIONS
// ============================================================

class _DialogActions
    extends StatelessWidget {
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
      padding:
      const EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20,
      ),
      child: Wrap(
        alignment:
        WrapAlignment.end,
        spacing: 10,
        runSpacing: 8,
        children: [
          OutlinedButton(
            onPressed: isSaving
                ? null
                : onCancel,
            child:
            const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed:
            isSaving
                ? null
                : onSave,
            icon: isSaving
                ? const SizedBox(
              width: 16,
              height: 16,
              child:
              CircularProgressIndicator(
                strokeWidth: 2,
              ),
            )
                : const Icon(
              Icons.save,
            ),
            label: Text(
              isSaving
                  ? 'Saving...'
                  : 'Save',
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
    );
  }
}

// ============================================================
// COMMON UI
// ============================================================

class _InfoChip
    extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoChip({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration:
      BoxDecoration(
        color:
        primaryBlue.withOpacity(
          0.08,
        ),
        borderRadius:
        BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 15,
            color: primaryBlue,
          ),
          const SizedBox(
            width: 5,
          ),
          Flexible(
            child: Text(
              text,
              overflow:
              TextOverflow.ellipsis,
              style:
              const TextStyle(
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

// ============================================================
// INPUT DECORATION
// ============================================================

InputDecoration _inputDecoration(
    String label,
    IconData icon, {
      String? helperText,
      Widget? suffixIcon,
    }) {
  return InputDecoration(
    labelText: label,
    prefixIcon:
    Icon(icon),
    suffixIcon:
    suffixIcon,
    helperText:
    helperText,
    alignLabelWithHint:
    true,
    filled: true,
    fillColor:
    Colors.grey.shade50,
    border:
    OutlineInputBorder(
      borderRadius:
      BorderRadius.circular(
        12,
      ),
    ),
    enabledBorder:
    OutlineInputBorder(
      borderRadius:
      BorderRadius.circular(
        12,
      ),
      borderSide:
      BorderSide(
        color:
        Colors.grey.shade300,
      ),
    ),
    focusedBorder:
    OutlineInputBorder(
      borderRadius:
      BorderRadius.circular(
        12,
      ),
      borderSide:
      const BorderSide(
        color: primaryBlue,
        width: 2,
      ),
    ),
  );
}

// ============================================================
// NUMBER HELPERS
// ============================================================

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
  final number =
  _toDouble(value);

  if (number == null) {
    return '0.00';
  }

  return number.toStringAsFixed(
    2,
  );
}

// ============================================================
// MESSAGE
// ============================================================

void _showMessage(
    BuildContext context,
    String message, {
      bool isError = false,
    }) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content:
        Text(message),
        backgroundColor:
        isError
            ? Colors.red
            : Colors.green,
      ),
    );
}