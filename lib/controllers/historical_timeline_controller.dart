import 'package:flutter/material.dart';

import '../models/heritage_timeline_event.dart';
import '../services/heritage_timeline_service.dart';

class HistoricalTimelineController extends ChangeNotifier {
  final HeritageTimelineService _service;

  HistoricalTimelineController({HeritageTimelineService? service})
    : _service = service ?? HeritageTimelineService();

  List<HeritageTimelineEvent> _events = [];

  bool _isLoading = false;

  String? _errorMessage;

  HeritageTimelineEvent? _selectedEvent;

  List<HeritageTimelineEvent> get events => List.unmodifiable(_events);

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  HeritageTimelineEvent? get selectedEvent => _selectedEvent;

  bool get hasEvents => _events.isNotEmpty;

  // =========================================================
  // LOAD TIMELINE
  // =========================================================

  Future<void> loadTimeline(String historicalPlaceId) async {
    _isLoading = true;
    _errorMessage = null;

    notifyListeners();

    try {
      _events = await _service.getTimelineEvents(historicalPlaceId);

      if (_events.isNotEmpty) {
        _selectedEvent = _events.first;
      } else {
        _selectedEvent = null;
      }
    } catch (e) {
      _events = [];
      _selectedEvent = null;

      _errorMessage = 'Unable to load historical timeline.';
    } finally {
      _isLoading = false;

      notifyListeners();
    }
  }

  // =========================================================
  // SELECT YEAR / EVENT
  // =========================================================

  void selectEvent(HeritageTimelineEvent event) {
    _selectedEvent = event;

    notifyListeners();
  }

  // =========================================================
  // IMAGE URL
  // =========================================================

  String? getImageUrl(HeritageTimelineEvent event) {
    return _service.getTimelineImageUrl(event);
  }
}
