import 'dart:async';

import 'package:flutter/material.dart';

import '../models/audio_guide_item.dart';
import '../services/audio_guide_service.dart';
import '../services/translation_service.dart';
import '../services/tts_service.dart';

class AudioGuideController extends ChangeNotifier {
  // =========================================================
  // SERVICES
  // =========================================================

  final AudioGuideService _audioGuideService;

  final TtsService _ttsService;

  final TranslationService _translationService;

  AudioGuideController({
    AudioGuideService? audioGuideService,
    TtsService? ttsService,
    TranslationService? translationService,
  }) : _audioGuideService = audioGuideService ?? AudioGuideService(),
       _ttsService = ttsService ?? TtsService(),
       _translationService = translationService ?? TranslationService() {
    _configureTtsCallbacks();
  }

  // =========================================================
  // GENERAL STATE
  // =========================================================

  bool _isLoading = false;

  bool _isPlaying = false;

  bool _isPaused = false;

  bool _isPlayingFullStory = false;

  bool _isLoadingVoices = false;

  bool _isTranslating = false;

  String? _errorMessage;

  String? _translationErrorMessage;

  List<AudioGuideItem> _items = [];

  int _currentIndex = 0;

  String _currentSpokenText = '';

  int _currentStartOffset = 0;

  int _currentEndOffset = 0;

  String _currentWord = '';

  String? _historicalPlaceId;

  // =========================================================
  // LANGUAGE
  // =========================================================

  String _selectedLanguage = 'en';

  static const Map<String, String> availableLanguages = {
    'en': 'English',
    'ms': 'Bahasa Melayu',
    'zh': '中文',
  };

  // =========================================================
  // TRANSLATION CACHE
  // =========================================================

  final Map<String, Map<String, Map<String, String>>> _translationCache = {};

  // =========================================================
  // SPEED
  // =========================================================

  double _selectedSpeed = 1.0;

  static const List<double> availableSpeeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  // =========================================================
  // VOICES
  // =========================================================

  List<Map<String, dynamic>> _availableVoices = [];

  String? _selectedVoiceName;

  String? _selectedVoiceLocale;

  // =========================================================
  // GENERAL GETTERS
  // =========================================================

  bool get isLoading => _isLoading;

  bool get isPlaying => _isPlaying;

  bool get isPaused => _isPaused;

  bool get isPlayingFullStory => _isPlayingFullStory;

  bool get isLoadingVoices => _isLoadingVoices;

  bool get isTranslating => _isTranslating;

  String? get errorMessage => _errorMessage;

  String? get translationErrorMessage => _translationErrorMessage;

  bool get hasError => _errorMessage != null;

  bool get hasTranslationError => _translationErrorMessage != null;

  bool get hasItems => _items.isNotEmpty;

  List<AudioGuideItem> get items => List.unmodifiable(_items);

  int get currentIndex => _currentIndex;

  double get selectedSpeed => _selectedSpeed;

  // =========================================================
  // LANGUAGE GETTERS
  // =========================================================

  String get selectedLanguage => _selectedLanguage;

  String get selectedLanguageName =>
      availableLanguages[_selectedLanguage] ?? 'English';

  bool get isEnglishSelected => _selectedLanguage == 'en';

  // =========================================================
  // VOICE GETTERS
  // =========================================================

  List<Map<String, dynamic>> get availableVoices =>
      List.unmodifiable(_availableVoices);

  String? get selectedVoiceName => _selectedVoiceName;

  String? get selectedVoiceLocale => _selectedVoiceLocale;

  bool get isUsingDefaultVoice => _selectedVoiceName == null;

  String get selectedVoiceKey {
    if (_selectedVoiceName == null || _selectedVoiceLocale == null) {
      return 'default';
    }

    return '$_selectedVoiceName'
        '|$_selectedVoiceLocale';
  }

  // =========================================================
  // CURRENT ITEM
  // =========================================================

  AudioGuideItem? get currentItem {
    if (_items.isEmpty) {
      return null;
    }

    if (_currentIndex < 0 || _currentIndex >= _items.length) {
      return null;
    }

    return _items[_currentIndex];
  }

  String get currentWord => _currentWord;

  int get currentStartOffset => _currentStartOffset;

  int get currentEndOffset => _currentEndOffset;

  String get currentSpokenText => _currentSpokenText;

  bool get canGoPrevious => _items.isNotEmpty && _currentIndex > 0;

  bool get canGoNext => _items.isNotEmpty && _currentIndex < _items.length - 1;

  int get chapterCount => _items.length;

  // =========================================================
  // CURRENT DISPLAY TITLE
  // =========================================================

  String get currentDisplayTitle {
    final AudioGuideItem? item = currentItem;

    if (item == null) {
      return '';
    }

    return getDisplayTitle(item);
  }

  // =========================================================
  // CURRENT DISPLAY DESCRIPTION
  // =========================================================

  String get currentDisplayDescription {
    final AudioGuideItem? item = currentItem;

    if (item == null) {
      return '';
    }

    return getDisplayDescription(item);
  }

  // =========================================================
  // CONFIGURE TTS CALLBACKS
  // =========================================================

  void _configureTtsCallbacks() {
    _ttsService.onStart = () {
      _isPlaying = true;

      _isPaused = false;

      notifyListeners();
    };

    _ttsService.onPause = () {
      _isPlaying = false;

      _isPaused = true;

      notifyListeners();
    };

    _ttsService.onContinue = () {
      _isPlaying = true;

      _isPaused = false;

      notifyListeners();
    };

    _ttsService.onCancel = () {
      _isPlaying = false;

      _isPaused = false;

      notifyListeners();
    };

    _ttsService.onProgress = (text, startOffset, endOffset, word) {
      _currentSpokenText = text;

      _currentStartOffset = startOffset;

      _currentEndOffset = endOffset;

      _currentWord = word;

      notifyListeners();
    };

    _ttsService.onComplete = () async {
      _isPlaying = false;

      _isPaused = false;

      notifyListeners();

      if (_isPlayingFullStory) {
        await _playNextChapterAutomatically();
      }
    };

    _ttsService.onError = (message) {
      _isPlaying = false;

      _isPaused = false;

      _isPlayingFullStory = false;

      _errorMessage = 'Unable to play audio guide.';

      debugPrint('TTS error: $message');

      notifyListeners();
    };
  }

  // =========================================================
  // LOAD AUDIO GUIDE
  // =========================================================

  Future<void> loadAudioGuide(String historicalPlaceId) async {
    if (_isLoading) {
      return;
    }

    _isLoading = true;

    _errorMessage = null;

    _translationErrorMessage = null;

    _historicalPlaceId = historicalPlaceId;

    _items = [];

    _currentIndex = 0;

    _translationCache.clear();

    _resetProgress();

    notifyListeners();

    try {
      await _ttsService.initialize();

      await _ttsService.setSpeechRate(_mapSpeedToTtsRate(_selectedSpeed));

      await _applyTtsLanguage();

      await loadVoices();

      _items = await _audioGuideService.getAudioGuideItems(historicalPlaceId);

      if (_items.isEmpty) {
        _errorMessage = 'No audio guide stories are available yet.';
      }

      if (_items.isNotEmpty && _selectedLanguage != 'en') {
        await _translateAllItems(_selectedLanguage);
      }
    } catch (e) {
      debugPrint('Failed to load audio guide: $e');

      _errorMessage = 'Unable to load audio guide stories.';
    } finally {
      _isLoading = false;

      notifyListeners();
    }
  }

  // =========================================================
  // CHANGE LANGUAGE
  // =========================================================

  Future<void> changeLanguage(String languageCode) async {
    if (!availableLanguages.containsKey(languageCode)) {
      return;
    }

    if (_selectedLanguage == languageCode) {
      return;
    }

    await _ttsService.stop();

    _isPlaying = false;

    _isPaused = false;

    _isPlayingFullStory = false;

    _translationErrorMessage = null;

    _selectedLanguage = languageCode;

    _selectedVoiceName = null;

    _selectedVoiceLocale = null;

    _resetProgress();

    notifyListeners();

    try {
      if (languageCode != 'en') {
        await _translateAllItems(languageCode);
      }

      await _applyTtsLanguage();

      await loadVoices();

      notifyListeners();
    } catch (e) {
      debugPrint('Language change failed: $e');

      _translationErrorMessage =
          'Unable to translate this story. Please try again.';

      notifyListeners();
    }
  }

  // =========================================================
  // TRANSLATE ALL AUDIO GUIDE ITEMS
  // =========================================================

  Future<void> _translateAllItems(String targetLanguageCode) async {
    if (targetLanguageCode == 'en') {
      return;
    }

    if (_items.isEmpty) {
      return;
    }

    final Map<String, Map<String, String>>? existingLanguageCache =
        _translationCache[targetLanguageCode];

    if (existingLanguageCache != null &&
        existingLanguageCache.length == _items.length) {
      return;
    }

    _isTranslating = true;

    _translationErrorMessage = null;

    notifyListeners();

    try {
      final Map<String, Map<String, String>> translatedItems = {};

      for (final AudioGuideItem item in _items) {
        final List<String> translated = await _translationService
            .translateTexts(
              texts: [item.eventTitle, item.eventDescription],
              sourceLanguageCode: 'en',
              targetLanguageCode: targetLanguageCode,
            );

        final String translatedTitle = translated.isNotEmpty
            ? translated[0]
            : item.eventTitle;

        final String translatedDescription = translated.length > 1
            ? translated[1]
            : item.eventDescription;

        translatedItems[item.id] = {
          'title': translatedTitle,
          'description': translatedDescription,
        };
      }

      _translationCache[targetLanguageCode] = translatedItems;

      debugPrint('=========================================');

      debugPrint('TRANSLATION COMPLETED');

      debugPrint('Language: $targetLanguageCode');

      debugPrint('Chapters: ${translatedItems.length}');

      debugPrint('=========================================');
    } catch (e) {
      debugPrint('Failed to translate audio guide: $e');

      _translationErrorMessage = 'Unable to translate the audio guide.';

      rethrow;
    } finally {
      _isTranslating = false;

      notifyListeners();
    }
  }

  // =========================================================
  // GET DISPLAY TITLE
  // =========================================================

  String getDisplayTitle(AudioGuideItem item) {
    if (_selectedLanguage == 'en') {
      return item.eventTitle;
    }

    final String? translatedTitle =
        _translationCache[_selectedLanguage]?[item.id]?['title'];

    if (translatedTitle == null || translatedTitle.trim().isEmpty) {
      return item.eventTitle;
    }

    return translatedTitle;
  }

  // =========================================================
  // GET DISPLAY DESCRIPTION
  // =========================================================

  String getDisplayDescription(AudioGuideItem item) {
    if (_selectedLanguage == 'en') {
      return item.eventDescription;
    }

    final String? translatedDescription =
        _translationCache[_selectedLanguage]?[item.id]?['description'];

    if (translatedDescription == null || translatedDescription.trim().isEmpty) {
      return item.eventDescription;
    }

    return translatedDescription;
  }

  // =========================================================
  // APPLY TTS LANGUAGE
  // =========================================================

  Future<void> _applyTtsLanguage() async {
    final String locale = _getTtsLocale(_selectedLanguage);

    await _ttsService.setLanguage(locale);
  }

  // =========================================================
  // GET TTS LOCALE
  // =========================================================

  String _getTtsLocale(String languageCode) {
    switch (languageCode) {
      case 'ms':
        return 'ms-MY';

      case 'zh':
        return 'zh-CN';

      case 'en':
      default:
        return 'en-US';
    }
  }

  // =========================================================
  // LOAD DEVICE VOICES
  // =========================================================

  Future<void> loadVoices() async {
    _isLoadingVoices = true;

    notifyListeners();

    try {
      final List<Map<String, dynamic>> allVoices = await _ttsService
          .getAvailableVoices();

      final String languagePrefix = _getVoiceLanguagePrefix(_selectedLanguage);

      final List<Map<String, dynamic>> matchingVoices = allVoices.where((
        voice,
      ) {
        final String locale =
            voice['locale']?.toString().trim().toLowerCase() ?? '';

        return locale.startsWith(languagePrefix);
      }).toList();

      final Map<String, Map<String, dynamic>> uniqueVoices = {};

      for (final voice in matchingVoices) {
        final String locale =
            voice['locale']?.toString().trim().toLowerCase() ?? '';

        if (locale.isEmpty) {
          continue;
        }

        final String name =
            voice['name']?.toString().trim().toLowerCase() ?? '';

        final bool isNetwork = _isNetworkVoice(voice);

        if (!uniqueVoices.containsKey(locale)) {
          uniqueVoices[locale] = voice;

          continue;
        }

        final Map<String, dynamic> currentVoice = uniqueVoices[locale]!;

        final bool currentIsNetwork = _isNetworkVoice(currentVoice);

        if (currentIsNetwork && !isNetwork) {
          uniqueVoices[locale] = voice;

          continue;
        }

        final String currentName =
            currentVoice['name']?.toString().trim() ?? '';

        if (currentName.isEmpty && name.isNotEmpty) {
          uniqueVoices[locale] = voice;
        }
      }

      _availableVoices = uniqueVoices.values.toList();

      _availableVoices.sort((a, b) {
        final int aPriority = _getLocalePriority(a['locale']?.toString() ?? '');

        final int bPriority = _getLocalePriority(b['locale']?.toString() ?? '');

        if (aPriority != bPriority) {
          return aPriority.compareTo(bPriority);
        }

        final String aLocale = a['locale']?.toString() ?? '';

        final String bLocale = b['locale']?.toString() ?? '';

        return aLocale.compareTo(bLocale);
      });

      debugPrint('=========================================');

      debugPrint('TTS VOICES');

      debugPrint('Selected language: $_selectedLanguage');

      debugPrint('Raw matching voices: ${matchingVoices.length}');

      debugPrint('Unique voices: ${_availableVoices.length}');

      for (final voice in _availableVoices) {
        debugPrint('${voice['locale']} | ${voice['name']}');
      }

      debugPrint('=========================================');
    } catch (e) {
      debugPrint('Failed to load TTS voices: $e');

      _availableVoices = [];
    } finally {
      _isLoadingVoices = false;

      notifyListeners();
    }
  }

  // =========================================================
  // VOICE LANGUAGE PREFIX
  // =========================================================

  String _getVoiceLanguagePrefix(String languageCode) {
    switch (languageCode) {
      case 'ms':
        return 'ms';

      case 'zh':
        return 'zh';

      case 'en':
      default:
        return 'en';
    }
  }

  // =========================================================
  // CHECK IF VOICE IS NETWORK-BASED
  // =========================================================

  bool _isNetworkVoice(Map<String, dynamic> voice) {
    final String name = voice['name']?.toString().toLowerCase() ?? '';

    final String networkRequired =
        voice['network_required']?.toString().toLowerCase() ?? '';

    if (name.contains('network')) {
      return true;
    }

    if (networkRequired == 'true' || networkRequired == '1') {
      return true;
    }

    return false;
  }

  // =========================================================
  // FRIENDLY LOCALE SORT ORDER
  // =========================================================

  int _getLocalePriority(String locale) {
    final String value = locale.trim().toLowerCase();

    if (value.startsWith('ms-my')) {
      return 0;
    }

    if (value.startsWith('zh-cn')) {
      return 0;
    }

    if (value.startsWith('zh-tw')) {
      return 1;
    }

    if (value.startsWith('zh-hk')) {
      return 2;
    }

    if (value.startsWith('en-my')) {
      return 0;
    }

    if (value.startsWith('en-sg')) {
      return 1;
    }

    if (value.startsWith('en-us')) {
      return 2;
    }

    if (value.startsWith('en-gb')) {
      return 3;
    }

    if (value.startsWith('en-au')) {
      return 4;
    }

    if (value.startsWith('en-ca')) {
      return 5;
    }

    if (value.startsWith('en-in')) {
      return 6;
    }

    if (value.startsWith('en-ie')) {
      return 7;
    }

    return 100;
  }

  // =========================================================
  // GET VOICE KEY
  // =========================================================

  String getVoiceKey(Map<String, dynamic> voice) {
    final String name = voice['name']?.toString() ?? '';

    final String locale = voice['locale']?.toString() ?? '';

    return '$name|$locale';
  }

  // =========================================================
  // FRIENDLY VOICE NAME
  // =========================================================

  String getVoiceDisplayName(Map<String, dynamic> voice) {
    final String locale = voice['locale']?.toString().trim() ?? '';

    final String name = voice['name']?.toString().trim() ?? '';

    final String localeLower = locale.toLowerCase();

    if (localeLower.startsWith('ms-my')) {
      return 'Bahasa Melayu';
    }

    if (localeLower.startsWith('ms')) {
      return 'Malay Voice';
    }

    if (localeLower.startsWith('zh-cn')) {
      return 'Mandarin Chinese';
    }

    if (localeLower.startsWith('zh-tw')) {
      return 'Traditional Chinese';
    }

    if (localeLower.startsWith('zh-hk')) {
      return 'Hong Kong Chinese';
    }

    if (localeLower.startsWith('zh')) {
      return 'Chinese Voice';
    }

    if (localeLower.startsWith('en-my')) {
      return 'Malaysian English';
    }

    if (localeLower.startsWith('en-sg')) {
      return 'Singapore English';
    }

    if (localeLower.startsWith('en-us')) {
      return 'US English';
    }

    if (localeLower.startsWith('en-gb')) {
      return 'UK English';
    }

    if (localeLower.startsWith('en-au')) {
      return 'Australian English';
    }

    if (localeLower.startsWith('en-ca')) {
      return 'Canadian English';
    }

    if (localeLower.startsWith('en-in')) {
      return 'Indian English';
    }

    if (localeLower.startsWith('en-ie')) {
      return 'Irish English';
    }

    if (localeLower.startsWith('en-nz')) {
      return 'New Zealand English';
    }

    if (localeLower.startsWith('en-za')) {
      return 'South African English';
    }

    if (locale.isNotEmpty) {
      return locale;
    }

    if (name.isNotEmpty) {
      return name;
    }

    return 'Voice';
  }

  // =========================================================
  // VOICE DESCRIPTION
  // =========================================================

  String getVoiceDescription(Map<String, dynamic> voice) {
    final String locale = voice['locale']?.toString().trim() ?? '';

    final dynamic genderValue = voice['gender'];

    final String gender = genderValue?.toString().trim() ?? '';

    final List<String> parts = [];

    if (locale.isNotEmpty) {
      parts.add(locale);
    }

    if (gender.isNotEmpty &&
        gender.toLowerCase() != 'null' &&
        gender.toLowerCase() != 'unknown') {
      parts.add(_formatGender(gender));
    }

    if (_isNetworkVoice(voice)) {
      parts.add('Network voice');
    } else {
      parts.add('Device voice');
    }

    return parts.join(' · ');
  }

  // =========================================================
  // FORMAT GENDER
  // =========================================================

  String _formatGender(String gender) {
    final String lower = gender.toLowerCase();

    if (lower.contains('female')) {
      return 'Female';
    }

    if (lower.contains('male')) {
      return 'Male';
    }

    return gender;
  }

  // =========================================================
  // CURRENT VOICE DISPLAY NAME
  // =========================================================

  String get selectedVoiceDisplayName {
    if (_selectedVoiceName == null || _selectedVoiceLocale == null) {
      return 'Default';
    }

    for (final voice in _availableVoices) {
      if (getVoiceKey(voice) == selectedVoiceKey) {
        return getVoiceDisplayName(voice);
      }
    }

    return 'Selected Voice';
  }

  // =========================================================
  // CHANGE VOICE
  // =========================================================

  Future<void> changeVoice(String voiceKey) async {
    final bool wasPlaying = _isPlaying;

    final bool wasFullStory = _isPlayingFullStory;

    await _ttsService.stop();

    _isPlaying = false;

    _isPaused = false;

    _isPlayingFullStory = false;

    if (voiceKey == 'default') {
      _selectedVoiceName = null;

      _selectedVoiceLocale = null;

      await _ttsService.useDefaultVoice();

      await _applyTtsLanguage();
    } else {
      Map<String, dynamic>? selectedVoice;

      for (final voice in _availableVoices) {
        if (getVoiceKey(voice) == voiceKey) {
          selectedVoice = voice;

          break;
        }
      }

      if (selectedVoice == null) {
        notifyListeners();

        return;
      }

      final String? name = selectedVoice['name']?.toString();

      final String? locale = selectedVoice['locale']?.toString();

      if (name == null || locale == null || name.isEmpty || locale.isEmpty) {
        return;
      }

      _selectedVoiceName = name;

      _selectedVoiceLocale = locale;

      await _ttsService.setVoice(name: name, locale: locale);
    }

    notifyListeners();

    if (wasPlaying) {
      if (wasFullStory) {
        _isPlayingFullStory = true;

        await _speakCurrentFullStoryChapter();
      } else {
        await playCurrentChapter();
      }
    }
  }

  // =========================================================
  // CHANGE SPEED
  // =========================================================

  Future<void> changeSpeed(double speed) async {
    if (!availableSpeeds.contains(speed)) {
      return;
    }

    final bool wasPlaying = _isPlaying;

    final bool wasFullStory = _isPlayingFullStory;

    await _ttsService.stop();

    _selectedSpeed = speed;

    _isPlaying = false;

    _isPaused = false;

    _isPlayingFullStory = false;

    final double ttsRate = _mapSpeedToTtsRate(speed);

    await _ttsService.setSpeechRate(ttsRate);

    notifyListeners();

    if (wasPlaying) {
      if (wasFullStory) {
        _isPlayingFullStory = true;

        await _speakCurrentFullStoryChapter();
      } else {
        await playCurrentChapter();
      }
    }
  }

  // =========================================================
  // MAP UI SPEED → TTS RATE
  // =========================================================

  double _mapSpeedToTtsRate(
      double speed,
      ) {
    if (speed == 0.5) {
      return 0.25;
    }

    if (speed == 0.75) {
      return 0.35;
    }

    if (speed == 1.0) {
      return 0.45;
    }

    if (speed == 1.25) {
      return 0.55;
    }

    if (speed == 1.5) {
      return 0.65;
    }

    if (speed == 2.0) {
      return 0.80;
    }

    return 0.45;
  }

  // =========================================================
  // PLAY CURRENT CHAPTER
  // =========================================================

  Future<void> playCurrentChapter() async {
    final AudioGuideItem? item = currentItem;

    if (item == null) {
      return;
    }

    if (_isTranslating) {
      return;
    }

    _isPlayingFullStory = false;

    _errorMessage = null;

    _resetProgress();

    notifyListeners();

    final String text = _buildChapterSpeechText(item);

    await _ttsService.speak(text);
  }

  // =========================================================
  // PLAY SPECIFIC CHAPTER
  // =========================================================

  Future<void> playChapter(int index) async {
    if (index < 0 || index >= _items.length) {
      return;
    }

    if (_isTranslating) {
      return;
    }

    await _ttsService.stop();

    _currentIndex = index;

    _isPlayingFullStory = false;

    _resetProgress();

    notifyListeners();

    await playCurrentChapter();
  }

  // =========================================================
  // PLAY FULL STORY
  // =========================================================

  Future<void> playFullStory() async {
    if (_items.isEmpty || _isTranslating) {
      return;
    }

    await _ttsService.stop();

    _currentIndex = 0;

    _isPlayingFullStory = true;

    _errorMessage = null;

    _resetProgress();

    notifyListeners();

    await _speakCurrentFullStoryChapter();
  }

  // =========================================================
  // SPEAK CURRENT FULL STORY CHAPTER
  // =========================================================

  Future<void> _speakCurrentFullStoryChapter() async {
    final AudioGuideItem? item = currentItem;

    if (item == null || _isTranslating) {
      _isPlayingFullStory = false;

      notifyListeners();

      return;
    }

    final String text = _buildChapterSpeechText(item);

    await _ttsService.speak(text);
  }

  // =========================================================
  // AUTO NEXT
  // =========================================================

  Future<void> _playNextChapterAutomatically() async {
    if (!_isPlayingFullStory) {
      return;
    }

    if (!canGoNext) {
      _isPlayingFullStory = false;

      _isPlaying = false;

      _isPaused = false;

      notifyListeners();

      return;
    }

    _currentIndex++;

    _resetProgress();

    notifyListeners();

    await _speakCurrentFullStoryChapter();
  }

  // =========================================================
  // NEXT CHAPTER
  // =========================================================

  Future<void> nextChapter() async {
    if (!canGoNext || _isTranslating) {
      return;
    }

    await _ttsService.stop();

    _currentIndex++;

    _isPlayingFullStory = false;

    _resetProgress();

    notifyListeners();

    await playCurrentChapter();
  }

  // =========================================================
  // PREVIOUS CHAPTER
  // =========================================================

  Future<void> previousChapter() async {
    if (!canGoPrevious || _isTranslating) {
      return;
    }

    await _ttsService.stop();

    _currentIndex--;

    _isPlayingFullStory = false;

    _resetProgress();

    notifyListeners();

    await playCurrentChapter();
  }

  // =========================================================
  // SELECT CHAPTER WITHOUT PLAYING
  // =========================================================

  Future<void> selectChapter(int index) async {
    if (index < 0 || index >= _items.length) {
      return;
    }

    await _ttsService.stop();

    _currentIndex = index;

    _isPlaying = false;

    _isPaused = false;

    _isPlayingFullStory = false;

    _resetProgress();

    notifyListeners();
  }

  // =========================================================
  // PAUSE
  // =========================================================

  Future<void> pause() async {
    if (!_isPlaying) {
      return;
    }

    await _ttsService.pause();
  }

  // =========================================================
  // STOP
  // =========================================================

  Future<void> stop() async {
    await _ttsService.stop();

    _isPlaying = false;

    _isPaused = false;

    _isPlayingFullStory = false;

    _resetProgress();

    notifyListeners();
  }

  // =========================================================
  // PLAY / PAUSE
  // =========================================================

  Future<void> togglePlayPause() async {
    if (_isTranslating) {
      return;
    }

    if (_isPlaying) {
      await pause();

      return;
    }

    await playCurrentChapter();
  }

  // =========================================================
  // GET IMAGE URL
  // =========================================================

  String? getImageUrl(AudioGuideItem item) {
    return _audioGuideService.getImageUrl(item);
  }

  // =========================================================
  // BUILD TTS TEXT
  // =========================================================

  String _buildChapterSpeechText(AudioGuideItem item) {
    final String title = getDisplayTitle(item);

    final String description = getDisplayDescription(item);

    if (_selectedLanguage == 'zh') {
      return '${item.eventYear}年。'
          '$title。'
          '$description';
    }

    return '${item.eventYear}. '
        '$title. '
        '$description';
  }

  // =========================================================
  // RESET PROGRESS
  // =========================================================

  void _resetProgress() {
    _currentSpokenText = '';

    _currentStartOffset = 0;

    _currentEndOffset = 0;

    _currentWord = '';
  }

  // =========================================================
  // REFRESH
  // =========================================================

  Future<void> refresh() async {
    final String? historicalPlaceId = _historicalPlaceId;

    if (historicalPlaceId == null || historicalPlaceId.isEmpty) {
      return;
    }

    await stop();

    await loadAudioGuide(historicalPlaceId);
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _ttsService.dispose();

    unawaited(_translationService.dispose());

    super.dispose();
  }
}