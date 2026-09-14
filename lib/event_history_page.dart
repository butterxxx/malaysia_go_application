import 'package:flutter/material.dart';
import 'database/database_link.dart';

class EventHistoryPage extends StatefulWidget {
  const EventHistoryPage({super.key});

  @override
  State<EventHistoryPage> createState() => _EventHistoryPageState();
}

class _EventHistoryPageState extends State<EventHistoryPage> {
  static const Color _backgroundColor = Color(0xFFF4F9FF);
  static const Color _primaryBlue = Color(0xFF07156A);
  static const Color _secondaryBlue = Color(0xFF5473E8);
  static const Color _successGreen = Color(0xFF2FA66A);

  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _history = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final supabase = DatabaseLink.client;
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw Exception('User is not logged in.');
      }

      final response = await supabase
          .from('event_attendance')
          .select('''
            id,
            event_id,
            checked_in_at,
            distance_meters,
            status,
            events (
              id,
              title,
              category,
              location,
              date_text,
              time_text,
              image_url
            )
          ''')
          .eq('user_id', user.id)
          .eq('status', 'successful')
          .order('checked_in_at', ascending: false);

      final List<Map<String, dynamic>> data =
      List<Map<String, dynamic>>.from(response);

      if (!mounted) return;

      setState(() {
        _history = data;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  String _formatCheckInDate(dynamic value) {
    if (value == null) return '';

    try {
      final DateTime dateTime =
      DateTime.parse(value.toString()).toLocal();

      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];

      final String day = dateTime.day.toString();
      final String month = months[dateTime.month - 1];
      final String year = dateTime.year.toString();

      int hour = dateTime.hour;
      final String period = hour >= 12 ? 'PM' : 'AM';

      if (hour == 0) {
        hour = 12;
      } else if (hour > 12) {
        hour -= 12;
      }

      final String minute =
      dateTime.minute.toString().padLeft(2, '0');

      return '$day $month $year • $hour:$minute $period';
    } catch (_) {
      return value.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: _backgroundColor,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: const Text(
          'History',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 24,
            fontWeight: FontWeight.w600,
            color: _primaryBlue,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: _primaryBlue,
          strokeWidth: 3,
        ),
      );
    }

    if (_errorMessage != null) {
      return _buildErrorState();
    }

    if (_history.isEmpty) {
      return _buildEmptyState();
    }

    return RefreshIndicator(
      color: _primaryBlue,
      backgroundColor: Colors.white,
      onRefresh: _loadHistory,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          20,
          12,
          20,
          32,
        ),
        itemCount: _history.length,
        separatorBuilder: (_, __) =>
        const SizedBox(height: 16),
        itemBuilder: (context, index) {
          return _buildHistoryCard(_history[index]);
        },
      ),
    );
  }

  Widget _buildHistoryCard(Map<String, dynamic> attendance) {
    final dynamic rawEvent = attendance['events'];

    final Map<String, dynamic> event =
    rawEvent is Map
        ? Map<String, dynamic>.from(rawEvent)
        : <String, dynamic>{};

    final String title =
    event['title']?.toString().trim().isNotEmpty == true
        ? event['title'].toString()
        : 'Event';

    final String category =
        event['category']?.toString() ?? '';

    final String location =
        event['location']?.toString() ?? '';

    final String imageUrl =
        event['image_url']?.toString() ?? '';

    final String checkedInDate =
    _formatCheckInDate(attendance['checked_in_at']);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildEventImage(imageUrl),

            Padding(
              padding: const EdgeInsets.fromLTRB(
                18,
                17,
                18,
                18,
              ),
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 17,
                            height: 1.35,
                            fontWeight: FontWeight.w600,
                            color: _primaryBlue,
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      _buildAttendedBadge(),
                    ],
                  ),

                  if (category.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      category,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color:
                        _secondaryBlue.withValues(
                          alpha: 0.95,
                        ),
                      ),
                    ),
                  ],

                  if (location.isNotEmpty) ...[
                    const SizedBox(height: 14),

                    Row(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.location_on_rounded,
                            size: 18,
                            color: _secondaryBlue,
                          ),
                        ),

                        const SizedBox(width: 7),

                        Expanded(
                          child: Text(
                            location,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              height: 1.5,
                              fontWeight: FontWeight.w400,
                              color: _primaryBlue
                                  .withValues(alpha: 0.68),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 15),

                  Container(
                    height: 1,
                    color: const Color(0xFFE8ECF5),
                  ),

                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF3FF),
                          borderRadius:
                          BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.schedule_rounded,
                          size: 18,
                          color: _secondaryBlue,
                        ),
                      ),

                      const SizedBox(width: 11),

                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Checked in',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: _primaryBlue
                                    .withValues(
                                  alpha: 0.48,
                                ),
                              ),
                            ),

                            const SizedBox(height: 2),

                            Text(
                              checkedInDate,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: _primaryBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEventImage(String imageUrl) {
    return SizedBox(
      width: double.infinity,
      height: 170,
      child: imageUrl.isNotEmpty
          ? Image.network(
        imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (
            context,
            error,
            stackTrace,
            ) {
          return _buildImagePlaceholder();
        },
        loadingBuilder: (
            context,
            child,
            loadingProgress,
            ) {
          if (loadingProgress == null) {
            return child;
          }

          return Container(
            color: const Color(0xFFEAF1FF),
            alignment: Alignment.center,
            child:
            const CircularProgressIndicator(
              strokeWidth: 2.5,
              color: _primaryBlue,
            ),
          );
        },
      )
          : _buildImagePlaceholder(),
    );
  }

  Widget _buildImagePlaceholder() {
    return Container(
      color: const Color(0xFFEAF1FF),
      alignment: Alignment.center,
      child: const Icon(
        Icons.event_rounded,
        size: 48,
        color: Color(0xFF9AAAE8),
      ),
    );
  }

  Widget _buildAttendedBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF8F1),
        borderRadius: BorderRadius.circular(100),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.check_circle_rounded,
            color: _successGreen,
            size: 15,
          ),
          SizedBox(width: 5),
          Text(
            'Attended',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _successGreen,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return RefreshIndicator(
      color: _primaryBlue,
      onRefresh: _loadHistory,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: 32,
        ),
        children: [
          SizedBox(
            height:
            MediaQuery.of(context).size.height * 0.18,
          ),

          Container(
            width: 92,
            height: 92,
            decoration: const BoxDecoration(
              color: Color(0xFFE8EFFF),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.history_rounded,
              size: 44,
              color: _secondaryBlue,
            ),
          ),

          const SizedBox(height: 24),

          const Text(
            'No event history yet',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: _primaryBlue,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            'Events will appear here after you successfully check in using “I’m Here”.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              height: 1.6,
              fontWeight: FontWeight.w400,
              color: _primaryBlue.withValues(
                alpha: 0.58,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 32,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 82,
              height: 82,
              decoration: const BoxDecoration(
                color: Color(0xFFFFEEEE),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                size: 38,
                color: Color(0xFFD75555),
              ),
            ),

            const SizedBox(height: 22),

            const Text(
              'Unable to load history',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: _primaryBlue,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              'Please try again.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                color: _primaryBlue.withValues(
                  alpha: 0.55,
                ),
              ),
            ),

            const SizedBox(height: 22),

            SizedBox(
              height: 46,
              child: ElevatedButton.icon(
                onPressed: _loadHistory,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius:
                    BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(
                  Icons.refresh_rounded,
                  size: 19,
                ),
                label: const Text(
                  'Try Again',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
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