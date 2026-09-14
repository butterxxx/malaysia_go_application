import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'database/database_link.dart';
import 'explore_page.dart';

enum _CheckpointCategory {
  unlocked,
  locked,
}

enum _CheckpointCity {
  all,
  penang,
  ipoh,
  melaka,
  kl,
}

class NfcCheckpointPage extends StatefulWidget {
  const NfcCheckpointPage({super.key});

  @override
  State<NfcCheckpointPage> createState() =>
      _NfcCheckpointPageState();
}

class _NfcCheckpointPageState
    extends State<NfcCheckpointPage> {
  static const Color _navy = Color(0xFF07156A);
  static const Color _blue = Color(0xFF1155F5);
  static const Color _grey = Color(0xFF7481A3);
  static const Color _lightBlue = Color(0xFFF2F7FF);
  static const Color _border = Color(0xFFD6E4FF);

  _CheckpointCategory _selectedCategory =
      _CheckpointCategory.locked;

  _CheckpointCity _selectedCity = _CheckpointCity.all;

  bool _isLoading = true;
  String? _loadError;

  Position? _currentPosition;
  bool _isLoadingLocation = false;

  List<_NfcCheckpointItem> _allCheckpoints = [];

  @override
  void initState() {
    super.initState();
    _loadCheckpointData();
    _loadUserLocation();
  }

  Future<void> _loadUserLocation() async {
    if (_isLoadingLocation) {
      return;
    }

    if (mounted) {
      setState(() {
        _isLoadingLocation = true;
      });
    } else {
      _isLoadingLocation = true;
    }

    try {
      final bool serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        debugPrint(
          'CHECKPOINT LOCATION: location service disabled',
        );
        return;
      }

      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission =
        await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        debugPrint(
          'CHECKPOINT LOCATION: permission denied',
        );
        return;
      }

      // Show a distance quickly if Android/iOS already has a recent fix.
      final Position? lastKnown =
      await Geolocator.getLastKnownPosition();

      if (lastKnown != null && mounted) {
        setState(() {
          _currentPosition = lastKnown;
        });
      }

      // Then refresh with the user's actual current position.
      final Position position =
      await Geolocator.getCurrentPosition(
        locationSettings:
        const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
        ),
      ).timeout(
        const Duration(seconds: 15),
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _currentPosition = position;
      });

      debugPrint(
        'CHECKPOINT LOCATION READY: '
            '${position.latitude}, ${position.longitude}',
      );
    } catch (e, stackTrace) {
      debugPrint(
        'CHECKPOINT LOCATION ERROR: $e',
      );
      debugPrint(
        'CHECKPOINT LOCATION STACK: $stackTrace',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingLocation = false;
        });
      } else {
        _isLoadingLocation = false;
      }
    }
  }

  double? _distanceMetersTo(
      _NfcCheckpointItem checkpoint,
      ) {
    final Position? position =
        _currentPosition;

    if (position == null) {
      return null;
    }

    if (checkpoint.latitude == 0.0 &&
        checkpoint.longitude == 0.0) {
      return null;
    }

    return Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      checkpoint.latitude,
      checkpoint.longitude,
    );
  }

  String? _distanceLabelFor(
      _NfcCheckpointItem checkpoint,
      ) {
    final double? meters =
    _distanceMetersTo(checkpoint);

    if (meters == null) {
      return null;
    }

    if (meters < 1000) {
      return '${meters.round()} m away';
    }

    final double km = meters / 1000;

    if (km < 10) {
      return '${km.toStringAsFixed(1)} km away';
    }

    return '${km.round()} km away';
  }

  Future<void> _loadCheckpointData() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }

    try {
      final List<dynamic> checkpointResponse =
      await DatabaseLink.client
          .from('nfc_checkpoints')
          .select(
        'id, checkpoint_code, name, short_name, object_name, '
            'where_to_find, cultural_story, reward, latitude, longitude, '
            'image_url, badge_image_path, active, unlock_order, city',
      )
          .eq('active', true)
          .order(
        'unlock_order',
        ascending: true,
      );

      final user =
          DatabaseLink.client.auth.currentUser;

      final Set<String> completedCheckpointIds = {};

      if (user != null) {
        final List<dynamic> progressResponse =
        await DatabaseLink.client
            .from('user_nfc_progress')
            .select(
          'checkpoint_id, completed',
        )
            .eq('user_id', user.id)
            .eq('completed', true);

        for (final dynamic raw in progressResponse) {
          final Map<String, dynamic> row =
          Map<String, dynamic>.from(
            raw as Map,
          );

          final String checkpointId =
              row['checkpoint_id']?.toString() ?? '';

          if (checkpointId.isNotEmpty) {
            completedCheckpointIds.add(
              checkpointId,
            );
          }
        }
      }

      final List<_NfcCheckpointItem> parsed =
      checkpointResponse
          .map<_NfcCheckpointItem>(
            (dynamic raw) {
          final Map<String, dynamic> row =
          Map<String, dynamic>.from(
            raw as Map,
          );

          return _NfcCheckpointItem(
            databaseId:
            row['id']?.toString() ?? '',
            checkpointCode:
            row['checkpoint_code']
                ?.toString() ??
                '',
            name:
            row['name']?.toString() ??
                'NFC Checkpoint',
            shortName:
            row['short_name']
                ?.toString() ??
                row['name']?.toString() ??
                'NFC',
            objectName:
            row['object_name']
                ?.toString() ??
                'Checkpoint Object',
            whereToFind:
            row['where_to_find']
                ?.toString() ??
                '',
            culturalStory:
            row['cultural_story']
                ?.toString() ??
                '',
            reward:
            (row['reward'] as num?)
                ?.toInt() ??
                10,
            latitude:
            (row['latitude'] as num?)
                ?.toDouble() ??
                0.0,
            longitude:
            (row['longitude'] as num?)
                ?.toDouble() ??
                0.0,
            imageUrl:
            row['image_url']
                ?.toString() ??
                '',
            badgeImagePath:
            row['badge_image_path']
                ?.toString() ??
                '',
            badgeImageUrl:
            (row['badge_image_path']
                ?.toString()
                .trim()
                .isNotEmpty ??
                false)
                ? DatabaseLink.client.storage
                .from('Badges')
                .getPublicUrl(
              row['badge_image_path']
                  .toString()
                  .trim(),
            )
                : '',
            unlockOrder:
            (row['unlock_order'] as num?)
                ?.toInt() ??
                1,
            city:
            row['city']?.toString() ?? '',
            isCompleted:
            completedCheckpointIds.contains(
              row['id']?.toString() ?? '',
            ),
          );
        },
      )
          .toList();

      // -------------------------------------------------------------
      // STATUS RULE
      //
      // Unlocked:
      // The current user has already scanned and completed this
      // checkpoint. A completed row must exist in user_nfc_progress.
      //
      // Locked:
      // The current user has not scanned/completed this checkpoint yet.
      //
      // There is NO automatic "next checkpoint" unlock.
      // -------------------------------------------------------------

      for (final _NfcCheckpointItem checkpoint
      in parsed) {
        checkpoint.status =
        checkpoint.isCompleted
            ? _NfcCheckpointStatus.unlocked
            : _NfcCheckpointStatus.locked;
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _allCheckpoints = parsed;
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint(
        'NFC CHECKPOINT PAGE LOAD ERROR: $e',
      );
      debugPrint(
        'NFC CHECKPOINT PAGE LOAD STACK: '
            '$stackTrace',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _loadError = e.toString();
      });
    }
  }

  int _countFor(
      _CheckpointCategory category,
      ) {
    return _allCheckpoints.where((item) {
      switch (category) {
        case _CheckpointCategory.unlocked:
          return item.status ==
              _NfcCheckpointStatus.unlocked;
        case _CheckpointCategory.locked:
          return item.status ==
              _NfcCheckpointStatus.locked;
      }
    }).length;
  }

  List<_NfcCheckpointItem> get _visibleItems {
    final List<_NfcCheckpointItem> items =
    _allCheckpoints.where((item) {
      final bool matchesStatus;

      switch (_selectedCategory) {
        case _CheckpointCategory.unlocked:
          matchesStatus =
              item.status ==
                  _NfcCheckpointStatus.unlocked;
          break;
        case _CheckpointCategory.locked:
          matchesStatus =
              item.status ==
                  _NfcCheckpointStatus.locked;
          break;
      }

      if (!matchesStatus) {
        return false;
      }

      if (_selectedCity ==
          _CheckpointCity.all) {
        return true;
      }

      return item.cityKey ==
          _selectedCity;
    }).toList();

    // All = nearest checkpoint first.
    // If location is unavailable, keep the original DB unlock_order.
    if (_selectedCity ==
        _CheckpointCity.all &&
        _currentPosition != null) {
      items.sort((a, b) {
        final double? distanceA =
        _distanceMetersTo(a);
        final double? distanceB =
        _distanceMetersTo(b);

        if (distanceA == null &&
            distanceB == null) {
          return a.unlockOrder
              .compareTo(b.unlockOrder);
        }

        if (distanceA == null) {
          return 1;
        }

        if (distanceB == null) {
          return -1;
        }

        final int byDistance =
        distanceA.compareTo(distanceB);

        if (byDistance != 0) {
          return byDistance;
        }

        return a.unlockOrder
            .compareTo(b.unlockOrder);
      });
    }

    return items;
  }

  String _cityLabel(_CheckpointCity city) {
    switch (city) {
      case _CheckpointCity.all:
        return 'All';
      case _CheckpointCity.penang:
        return 'Penang';
      case _CheckpointCity.ipoh:
        return 'Ipoh';
      case _CheckpointCity.melaka:
        return 'Melaka';
      case _CheckpointCity.kl:
        return 'KL';
    }
  }

  int _countForCity(_CheckpointCity city) {
    return _allCheckpoints.where((item) {
      final bool matchesStatus =
      _selectedCategory == _CheckpointCategory.unlocked
          ? item.status == _NfcCheckpointStatus.unlocked
          : item.status == _NfcCheckpointStatus.locked;

      if (!matchesStatus) {
        return false;
      }

      if (city == _CheckpointCity.all) {
        return true;
      }

      return item.cityKey == city;
    }).length;
  }

  String get _sectionTitle {
    switch (_selectedCategory) {
      case _CheckpointCategory.unlocked:
        return 'Completed Checkpoints';
      case _CheckpointCategory.locked:
        return 'To Explore Checkpoints';
    }
  }

  String get _emptyMessage {
    switch (_selectedCategory) {
      case _CheckpointCategory.unlocked:
        return 'No completed checkpoints yet.';
      case _CheckpointCategory.locked:
        return 'No checkpoints left to explore. You have completed them all!';
    }
  }

  void _openCheckpointOnMap(
      _NfcCheckpointItem checkpoint,
      ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => KyExplorePage(
          showNfcCheckpoints: true,
          focusNfcCheckpointCode:
          checkpoint.checkpointCode,
        ),
      ),
    ).then((_) {
      if (mounted) {
        _loadCheckpointData();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
      const Color(0xFFF7FAFF),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _buildHeader(),
                _buildCategorySelector(),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async {
                      await Future.wait([
                        _loadCheckpointData(),
                        _loadUserLocation(),
                      ]);
                    },
                    color: _blue,
                    child: _buildBody(),
                  ),
                ),
              ],
            ),

            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                child:
                _BottomGrassDecoration(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        14,
        8,
        14,
        0,
      ),
      child: SizedBox(
        height: 112,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Positioned(
              left: 0,
              top: 2,
              child: Material(
                color: Colors.white,
                elevation: 3,
                shadowColor:
                Colors.black.withOpacity(
                  0.10,
                ),
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: () {
                    Navigator.of(context)
                        .maybePop();
                  },
                  customBorder:
                  const CircleBorder(),
                  child: const SizedBox(
                    width: 46,
                    height: 46,
                    child: Icon(
                      Icons.arrow_back_rounded,
                      size: 25,
                      color: _blue,
                    ),
                  ),
                ),
              ),
            ),

            const Positioned(
              left: 58,
              right: 58,
              top: 4,
              child: Column(
                children: [
                  Text(
                    'Checkpoints',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 24,
                      fontWeight:
                      FontWeight.w700,
                      color: _navy,
                    ),
                  ),
                  SizedBox(height: 7),
                  Text(
                    'Explore heritage locations and complete\nNFC checkpoints.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      height: 1.45,
                      fontWeight:
                      FontWeight.w500,
                      color: _grey,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategorySelector() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        22,
        2,
        22,
        14,
      ),
      child: Row(
        children: [
          Expanded(
            child: _CheckpointCategoryButton(
              label: 'To Explore',
              count: _countFor(
                _CheckpointCategory.locked,
              ),
              isSelected:
              _selectedCategory ==
                  _CheckpointCategory.locked,
              selectedColor:
              const Color(0xFF1155F5),
              onTap: () {
                setState(() {
                  _selectedCategory =
                      _CheckpointCategory.locked;
                });
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _CheckpointCategoryButton(
              label: 'Completed',
              count: _countFor(
                _CheckpointCategory.unlocked,
              ),
              isSelected:
              _selectedCategory ==
                  _CheckpointCategory.unlocked,
              selectedColor:
              const Color(0xFF2EC65B),
              onTap: () {
                setState(() {
                  _selectedCategory =
                      _CheckpointCategory.unlocked;
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCityFilter() {
    const List<_CheckpointCity> cities = [
      _CheckpointCity.all,
      _CheckpointCity.penang,
      _CheckpointCity.ipoh,
      _CheckpointCity.melaka,
      _CheckpointCity.kl,
    ];

    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 2),
        itemCount: cities.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final _CheckpointCity city = cities[index];
          final bool selected = _selectedCity == city;

          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: () {
                setState(() {
                  _selectedCity = city;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: selected ? _blue : Colors.white,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: selected ? _blue : _border,
                    width: 1.1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(
                        selected ? 0.07 : 0.025,
                      ),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _cityLabel(city),
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? Colors.white
                            : const Color(0xFF33415F),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Container(
                      constraints: const BoxConstraints(minWidth: 20),
                      height: 20,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? Colors.white.withOpacity(0.20)
                            : _lightBlue,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${_countForCity(city)}',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : _grey,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return ListView(
        physics:
        const AlwaysScrollableScrollPhysics(),
        padding:
        const EdgeInsets.only(
          top: 110,
          bottom: 110,
        ),
        children: const [
          Center(
            child:
            CircularProgressIndicator(),
          ),
        ],
      );
    }

    if (_loadError != null) {
      return ListView(
        physics:
        const AlwaysScrollableScrollPhysics(),
        padding:
        const EdgeInsets.fromLTRB(
          22,
          72,
          22,
          120,
        ),
        children: [
          Icon(
            Icons
                .cloud_off_rounded,
            size: 52,
            color: _grey
                .withOpacity(0.75),
          ),
          const SizedBox(height: 14),
          const Text(
            'Unable to load checkpoints',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              fontWeight:
              FontWeight.w700,
              color: _navy,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Check your connection and try again.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11.5,
              fontWeight:
              FontWeight.w500,
              color: _grey,
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: OutlinedButton.icon(
              onPressed:
              _loadCheckpointData,
              icon: const Icon(
                Icons.refresh_rounded,
              ),
              label:
              const Text('Retry'),
            ),
          ),
        ],
      );
    }

    final List<_NfcCheckpointItem>
    items = _visibleItems;

    return ListView(
      physics:
      const BouncingScrollPhysics(
        parent:
        AlwaysScrollableScrollPhysics(),
      ),
      padding:
      const EdgeInsets.fromLTRB(
        16,
        4,
        16,
        120,
      ),
      children: [
        Padding(
          padding:
          const EdgeInsets.only(
            left: 2,
            bottom: 10,
          ),
          child: Text(
            _sectionTitle,
            style: const TextStyle(
              fontFamily: 'Poppins',
              color: _navy,
              fontSize: 15.5,
              fontWeight:
              FontWeight.w700,
            ),
          ),
        ),

        _buildCityFilter(),

        if (_selectedCity == _CheckpointCity.all) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              if (_isLoadingLocation)
                const SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: Color(0xFF1155F5),
                  ),
                )
              else
                Icon(
                  _currentPosition != null
                      ? Icons.near_me_rounded
                      : Icons.location_off_rounded,
                  size: 14,
                  color: _currentPosition != null
                      ? const Color(0xFF1155F5)
                      : const Color(0xFF9AA6BE),
                ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  _isLoadingLocation
                      ? 'Getting your location...'
                      : _currentPosition != null
                      ? 'Nearest checkpoints first'
                      : 'Location unavailable - tap to retry',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: _currentPosition != null
                        ? const Color(0xFF7481A3)
                        : const Color(0xFF9AA6BE),
                  ),
                ),
              ),
              if (!_isLoadingLocation &&
                  _currentPosition == null)
                InkWell(
                  onTap: _loadUserLocation,
                  borderRadius: BorderRadius.circular(99),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.refresh_rounded,
                      size: 16,
                      color: Color(0xFF1155F5),
                    ),
                  ),
                ),
            ],
          ),
        ],

        const SizedBox(height: 12),

        if (items.isEmpty)
          _EmptyCheckpointCard(
            message: _emptyMessage,
          )
        else
          ...items.map(
                (checkpoint) =>
                Padding(
                  padding:
                  const EdgeInsets.only(
                    bottom: 12,
                  ),
                  child:
                  _CheckpointCard(
                    checkpoint:
                    checkpoint,
                    distanceLabel:
                    _distanceLabelFor(
                      checkpoint,
                    ),
                    onTap: () =>
                        _openCheckpointOnMap(
                          checkpoint,
                        ),
                  ),
                ),
          ),
      ],
    );
  }
}

enum _NfcCheckpointStatus {
  unlocked,
  locked,
}

class _NfcCheckpointItem {
  final String databaseId;
  final String checkpointCode;
  final String name;
  final String shortName;
  final String objectName;
  final String whereToFind;
  final String culturalStory;
  final int reward;
  final double latitude;
  final double longitude;
  final String imageUrl;
  final String badgeImagePath;
  final String badgeImageUrl;
  final int unlockOrder;
  final String city;
  final bool isCompleted;

  _CheckpointCity get cityKey {
    switch (city.trim().toLowerCase()) {
      case 'penang':
        return _CheckpointCity.penang;
      case 'ipoh':
        return _CheckpointCity.ipoh;
      case 'melaka':
      case 'malacca':
        return _CheckpointCity.melaka;
      case 'kl':
      case 'kuala lumpur':
        return _CheckpointCity.kl;
      default:
        return _CheckpointCity.all;
    }
  }

  _NfcCheckpointStatus status =
      _NfcCheckpointStatus.locked;

  _NfcCheckpointItem({
    required this.databaseId,
    required this.checkpointCode,
    required this.name,
    required this.shortName,
    required this.objectName,
    required this.whereToFind,
    required this.culturalStory,
    required this.reward,
    required this.latitude,
    required this.longitude,
    required this.imageUrl,
    required this.badgeImagePath,
    required this.badgeImageUrl,
    required this.unlockOrder,
    required this.city,
    required this.isCompleted,
  });
}

class _CheckpointCategoryButton
    extends StatelessWidget {
  const _CheckpointCategoryButton({
    required this.label,
    required this.count,
    required this.isSelected,
    required this.selectedColor,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool isSelected;
  final Color selectedColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius:
        BorderRadius.circular(18),
        child: AnimatedContainer(
          duration:
          const Duration(
            milliseconds: 180,
          ),
          height: 48,
          decoration: BoxDecoration(
            color: isSelected
                ? selectedColor
                : Colors.white,
            borderRadius:
            BorderRadius.circular(
              18,
            ),
            border: Border.all(
              color: isSelected
                  ? selectedColor
                  : const Color(
                0xFFD8E4F7,
              ),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black
                    .withOpacity(
                  isSelected
                      ? 0.08
                      : 0.035,
                ),
                blurRadius: 8,
                offset:
                const Offset(
                  0,
                  3,
                ),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment:
            MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow:
                  TextOverflow
                      .ellipsis,
                  style: TextStyle(
                    fontFamily:
                    'Poppins',
                    color: isSelected
                        ? Colors.white
                        : const Color(
                      0xFF33415F,
                    ),
                    fontSize: 10.5,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Container(
                constraints:
                const BoxConstraints(
                  minWidth: 23,
                ),
                height: 23,
                padding:
                const EdgeInsets
                    .symmetric(
                  horizontal: 6,
                ),
                alignment:
                Alignment.center,
                decoration:
                BoxDecoration(
                  color: isSelected
                      ? Colors.white
                      .withOpacity(
                    0.22,
                  )
                      : const Color(
                    0xFFF0F4FA,
                  ),
                  borderRadius:
                  BorderRadius
                      .circular(
                    99,
                  ),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontFamily:
                    'Poppins',
                    color: isSelected
                        ? Colors.white
                        : const Color(
                      0xFF5F6E8A,
                    ),
                    fontSize: 9.5,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CheckpointCard
    extends StatelessWidget {
  const _CheckpointCard({
    required this.checkpoint,
    required this.distanceLabel,
    required this.onTap,
  });

  final _NfcCheckpointItem checkpoint;
  final String? distanceLabel;
  final VoidCallback onTap;

  static const Color _navy =
  Color(0xFF07156A);
  static const Color _grey =
  Color(0xFF7481A3);

  Color get _statusColor {
    switch (checkpoint.status) {
      case _NfcCheckpointStatus.unlocked:
        return const Color(0xFF29B95A);
      case _NfcCheckpointStatus.locked:
        return const Color(0xFF1155F5);
    }
  }

  String get _statusText {
    switch (checkpoint.status) {
      case _NfcCheckpointStatus.unlocked:
        return 'Completed';
      case _NfcCheckpointStatus.locked:
        return 'To Explore';
    }
  }

  IconData get _statusIcon {
    switch (checkpoint.status) {
      case _NfcCheckpointStatus.unlocked:
        return Icons.check_circle_rounded;
      case _NfcCheckpointStatus.locked:
        return Icons.place_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool locked =
        checkpoint.status ==
            _NfcCheckpointStatus.locked;

    return Material(
      color: Colors.white,
      borderRadius:
      BorderRadius.circular(22),
      clipBehavior:
      Clip.antiAlias,
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius:
            BorderRadius.circular(
              22,
            ),
            border: Border.all(
              color:
              const Color(
                0xFFD6E4FF,
              ),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black
                    .withOpacity(
                  0.045,
                ),
                blurRadius: 12,
                offset:
                const Offset(
                  0,
                  4,
                ),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment:
            CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 112,
                height: 118,
                child:
                _CheckpointImage(
                  imageUrl:
                  checkpoint
                      .badgeImageUrl,
                ),
              ),

              Expanded(
                child: Padding(
                  padding:
                  const EdgeInsets
                      .fromLTRB(
                    13,
                    13,
                    10,
                    13,
                  ),
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                    children: [
                      Text(
                        checkpoint.name,
                        maxLines: 2,
                        overflow:
                        TextOverflow
                            .ellipsis,
                        style:
                        const TextStyle(
                          fontFamily:
                          'Poppins',
                          fontSize: 13,
                          height: 1.25,
                          fontWeight:
                          FontWeight
                              .w700,
                          color: _navy,
                        ),
                      ),
                      const SizedBox(
                        height: 4,
                      ),
                      Text(
                        checkpoint
                            .objectName,
                        maxLines: 2,
                        overflow:
                        TextOverflow
                            .ellipsis,
                        style:
                        const TextStyle(
                          fontFamily:
                          'Poppins',
                          fontSize: 10,
                          height: 1.3,
                          fontWeight:
                          FontWeight
                              .w500,
                          color: _grey,
                        ),
                      ),
                      const SizedBox(
                        height: 8,
                      ),

                      if (distanceLabel != null) ...[
                        _MiniPill(
                          icon:
                          Icons.near_me_rounded,
                          text:
                          distanceLabel!,
                          color:
                          const Color(
                            0xFF1155F5,
                          ),
                        ),
                        const SizedBox(
                          height: 6,
                        ),
                      ],

                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _MiniPill(
                            icon:
                            _statusIcon,
                            text:
                            _statusText,
                            color:
                            _statusColor,
                          ),
                          _MiniPill(
                            icon: Icons
                                .star_rounded,
                            text:
                            '+${checkpoint.reward} Points',
                            color:
                            const Color(
                              0xFFE6A300,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              SizedBox(
                width: 42,
                child: Center(
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration:
                    BoxDecoration(
                      color: const Color(
                        0xFFEAF2FF,
                      ),
                      shape:
                      BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.chevron_right_rounded,
                      color: Color(
                        0xFF1155F5,
                      ),
                      size: 21,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CheckpointImage
    extends StatelessWidget {
  const _CheckpointImage({
    required this.imageUrl,
  });

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    Widget image;

    if (imageUrl.trim().isNotEmpty) {
      image = Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFD7ECFF),
              Color(0xFFF2F8FF),
            ],
          ),
        ),
        alignment: Alignment.center,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Image.network(
            imageUrl,
            width: 82,
            height: 82,
            fit: BoxFit.contain,
            errorBuilder: (
                context,
                error,
                stackTrace,
                ) {
              return _placeholder();
            },
          ),
        ),
      );
    } else {
      image = _placeholder();
    }

    return ClipRRect(
      borderRadius:
      const BorderRadius.horizontal(
        left: Radius.circular(21),
      ),
      child: SizedBox.expand(
        child: image,
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      decoration:
      const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end:
          Alignment.bottomRight,
          colors: [
            Color(0xFFD7ECFF),
            Color(0xFFF2F8FF),
          ],
        ),
      ),
      child: const Center(
        child: Icon(
          Icons.account_balance_rounded,
          color: Color(0xFF6EA8F8),
          size: 37,
        ),
      ),
    );
  }
}

class _MiniPill
    extends StatelessWidget {
  const _MiniPill({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color:
        color.withOpacity(0.11),
        borderRadius:
        BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 12,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 8.5,
              fontWeight:
              FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCheckpointCard
    extends StatelessWidget {
  const _EmptyCheckpointCard({
    required this.message,
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding:
      const EdgeInsets.fromLTRB(
        18,
        34,
        18,
        34,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(22),
        border: Border.all(
          color:
          const Color(
            0xFFD6E4FF,
          ),
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.nfc_rounded,
            size: 40,
            color: Color(
              0xFF9AB8ED,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign:
            TextAlign.center,
            style:
            const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11.5,
              fontWeight:
              FontWeight.w500,
              color: Color(
                0xFF7481A3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================================
// BOTTOM GRASS DECORATION
// Matches the playful visual language used by the Game Hub.
// ======================================================================

class _BottomGrassDecoration
    extends StatelessWidget {
  const _BottomGrassDecoration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 70,
      child: Stack(
        children: [
          Positioned(
            left: -8,
            bottom: -7,
            child: _GrassCluster(
              flip: false,
            ),
          ),
          Positioned(
            right: -8,
            bottom: -7,
            child: _GrassCluster(
              flip: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _GrassCluster
    extends StatelessWidget {
  const _GrassCluster({
    required this.flip,
  });

  final bool flip;

  @override
  Widget build(BuildContext context) {
    Widget content = SizedBox(
      width: 112,
      height: 64,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            bottom: 0,
            child: Container(
              width: 88,
              height: 36,
              decoration:
              BoxDecoration(
                color:
                const Color(
                  0xFF7ED957,
                ),
                borderRadius:
                BorderRadius
                    .circular(
                  24,
                ),
              ),
            ),
          ),
          Positioned(
            left: 15,
            bottom: 10,
            child: Container(
              width: 42,
              height: 25,
              decoration:
              BoxDecoration(
                color:
                const Color(
                  0xFF56C05A,
                ),
                borderRadius:
                BorderRadius
                    .circular(
                  20,
                ),
              ),
            ),
          ),
          Positioned(
            left: 50,
            bottom: 8,
            child: Container(
              width: 33,
              height: 23,
              decoration:
              BoxDecoration(
                color:
                const Color(
                  0xFF8DE36A,
                ),
                borderRadius:
                BorderRadius
                    .circular(
                  20,
                ),
              ),
            ),
          ),
          const Positioned(
            left: 51,
            bottom: 19,
            child: _Flower(
              size: 16,
              petalColor:
              Color(
                0xFFFF6FAF,
              ),
              centerColor:
              Color(
                0xFFFFD84D,
              ),
            ),
          ),
          const Positioned(
            left: 27,
            bottom: 15,
            child: _Flower(
              size: 13,
              petalColor:
              Color(
                0xFFFFC94D,
              ),
              centerColor:
              Color(
                0xFFFF8A00,
              ),
            ),
          ),
          Positioned(
            left: 6,
            bottom: 21,
            child:
            Transform.rotate(
              angle: -0.5,
              child: Container(
                width: 18,
                height: 29,
                decoration:
                BoxDecoration(
                  color:
                  const Color(
                    0xFF4DBB63,
                  ),
                  borderRadius:
                  BorderRadius
                      .circular(
                    20,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 19,
            bottom: 27,
            child:
            Transform.rotate(
              angle: 0.35,
              child: Container(
                width: 16,
                height: 25,
                decoration:
                BoxDecoration(
                  color:
                  const Color(
                    0xFF63CC6F,
                  ),
                  borderRadius:
                  BorderRadius
                      .circular(
                    20,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 73,
            bottom: 20,
            child:
            Transform.rotate(
              angle: 0.4,
              child: Container(
                width: 14,
                height: 23,
                decoration:
                BoxDecoration(
                  color:
                  const Color(
                    0xFF5ACB6C,
                  ),
                  borderRadius:
                  BorderRadius
                      .circular(
                    20,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (flip) {
      return Transform(
        alignment:
        Alignment.center,
        transform:
        Matrix4.identity()
          ..scale(-1.0, 1.0),
        child: content,
      );
    }

    return content;
  }
}

class _Flower
    extends StatelessWidget {
  const _Flower({
    required this.size,
    required this.petalColor,
    required this.centerColor,
  });

  final double size;
  final Color petalColor;
  final Color centerColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment:
        Alignment.center,
        children: [
          Positioned(
            top: 0,
            child: _Petal(
              size: size * 0.42,
              color: petalColor,
            ),
          ),
          Positioned(
            bottom: 0,
            child: _Petal(
              size: size * 0.42,
              color: petalColor,
            ),
          ),
          Positioned(
            left: 0,
            child: _Petal(
              size: size * 0.42,
              color: petalColor,
            ),
          ),
          Positioned(
            right: 0,
            child: _Petal(
              size: size * 0.42,
              color: petalColor,
            ),
          ),
          Container(
            width: size * 0.34,
            height: size * 0.34,
            decoration:
            BoxDecoration(
              color: centerColor,
              shape:
              BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }
}

class _Petal
    extends StatelessWidget {
  const _Petal({
    required this.size,
    required this.color,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration:
      BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}