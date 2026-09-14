import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

class TtsService {
  // =========================================================
  // FLUTTER TTS
  // =========================================================

  final FlutterTts _flutterTts = FlutterTts();

  bool _isInitialized = false;

  // =========================================================
  // CURRENT SETTINGS
  // =========================================================

  String _currentLanguage = 'en-US';

  double _currentSpeechRate = 0.45;

  double _currentPitch = 1.0;

  double _currentVolume = 1.0;

  // =========================================================
  // GETTERS
  // =========================================================

  String get currentLanguage =>
      _currentLanguage;

  double get currentSpeechRate =>
      _currentSpeechRate;

  double get currentPitch =>
      _currentPitch;

  double get currentVolume =>
      _currentVolume;

  // =========================================================
  // CALLBACKS
  // =========================================================

  void Function()? onStart;

  void Function()? onComplete;

  void Function()? onCancel;

  void Function()? onPause;

  void Function()? onContinue;

  void Function(
      String text,
      int startOffset,
      int endOffset,
      String word,
      )? onProgress;

  void Function(String message)? onError;

  // =========================================================
  // INITIALIZE
  // =========================================================

  Future<void> initialize() async {
    if (_isInitialized) {
      return;
    }

    try {
      // -------------------------------------------------------
      // DEFAULT LANGUAGE
      // -------------------------------------------------------

      await _flutterTts.setLanguage(
        _currentLanguage,
      );

      // -------------------------------------------------------
      // DEFAULT SPEECH RATE
      //
      // UI 1.0x = flutter_tts 0.45
      // -------------------------------------------------------

      await _flutterTts.setSpeechRate(
        _currentSpeechRate,
      );

      // -------------------------------------------------------
      // DEFAULT PITCH
      // -------------------------------------------------------

      await _flutterTts.setPitch(
        _currentPitch,
      );

      // -------------------------------------------------------
      // DEFAULT VOLUME
      // -------------------------------------------------------

      await _flutterTts.setVolume(
        _currentVolume,
      );

      // -------------------------------------------------------
      // WAIT UNTIL SPEECH COMPLETES
      // -------------------------------------------------------

      await _flutterTts.awaitSpeakCompletion(
        true,
      );

      // =======================================================
      // START
      // =======================================================

      _flutterTts.setStartHandler(() {
        onStart?.call();
      });

      // =======================================================
      // COMPLETE
      // =======================================================

      _flutterTts.setCompletionHandler(() {
        onComplete?.call();
      });

      // =======================================================
      // CANCEL
      // =======================================================

      _flutterTts.setCancelHandler(() {
        onCancel?.call();
      });

      // =======================================================
      // PAUSE
      // =======================================================

      _flutterTts.setPauseHandler(() {
        onPause?.call();
      });

      // =======================================================
      // CONTINUE
      // =======================================================

      _flutterTts.setContinueHandler(() {
        onContinue?.call();
      });

      // =======================================================
      // PROGRESS
      // =======================================================

      _flutterTts.setProgressHandler(
            (
            String text,
            int startOffset,
            int endOffset,
            String word,
            ) {
          onProgress?.call(
            text,
            startOffset,
            endOffset,
            word,
          );
        },
      );

      // =======================================================
      // ERROR
      // =======================================================

      _flutterTts.setErrorHandler(
            (message) {
          final String errorMessage =
          message.toString();

          debugPrint(
            'TTS error: $errorMessage',
          );

          onError?.call(
            errorMessage,
          );
        },
      );

      _isInitialized = true;

      debugPrint(
        'TTS initialized successfully.',
      );
    } catch (e) {
      debugPrint(
        'Failed to initialize TTS: $e',
      );

      rethrow;
    }
  }

  // =========================================================
  // SPEAK
  // =========================================================

  Future<void> speak(
      String text,
      ) async {
    final String cleanText =
    text.trim();

    if (cleanText.isEmpty) {
      return;
    }

    await initialize();

    try {
      // Stop current speech first.
      await _flutterTts.stop();

      await _flutterTts.speak(
        cleanText,
      );
    } catch (e) {
      debugPrint(
        'Failed to speak text: $e',
      );

      rethrow;
    }
  }

  // =========================================================
  // PAUSE
  // =========================================================

  Future<void> pause() async {
    await initialize();

    try {
      await _flutterTts.pause();
    } catch (e) {
      debugPrint(
        'Failed to pause TTS: $e',
      );
    }
  }

  // =========================================================
  // STOP
  // =========================================================

  Future<void> stop() async {
    await initialize();

    try {
      await _flutterTts.stop();
    } catch (e) {
      debugPrint(
        'Failed to stop TTS: $e',
      );
    }
  }

  // =========================================================
  // SET LANGUAGE
  //
  // Examples:
  //
  // English:
  // en-US
  //
  // Bahasa Melayu:
  // ms-MY
  //
  // Chinese:
  // zh-CN
  // =========================================================

  Future<void> setLanguage(
      String languageCode,
      ) async {
    await initialize();

    final String cleanLanguageCode =
    languageCode.trim();

    if (cleanLanguageCode.isEmpty) {
      return;
    }

    try {
      final bool available =
      await isLanguageAvailable(
        cleanLanguageCode,
      );

      if (!available) {
        debugPrint(
          'TTS language is not available '
              'on this device: $cleanLanguageCode',
        );

        return;
      }

      await _flutterTts.setLanguage(
        cleanLanguageCode,
      );

      _currentLanguage =
          cleanLanguageCode;

      debugPrint(
        'TTS language changed to: '
            '$_currentLanguage',
      );
    } catch (e) {
      debugPrint(
        'Failed to set TTS language '
            '$cleanLanguageCode: $e',
      );

      rethrow;
    }
  }

  // =========================================================
  // SPEECH RATE
  // =========================================================

  Future<void> setSpeechRate(
      double rate,
      ) async {
    await initialize();

    try {
      await _flutterTts.setSpeechRate(
        rate,
      );

      _currentSpeechRate =
          rate;
    } catch (e) {
      debugPrint(
        'Failed to set speech rate: $e',
      );

      rethrow;
    }
  }

  // =========================================================
  // PITCH
  // =========================================================

  Future<void> setPitch(
      double pitch,
      ) async {
    await initialize();

    try {
      await _flutterTts.setPitch(
        pitch,
      );

      _currentPitch =
          pitch;
    } catch (e) {
      debugPrint(
        'Failed to set pitch: $e',
      );

      rethrow;
    }
  }

  // =========================================================
  // VOLUME
  // =========================================================

  Future<void> setVolume(
      double volume,
      ) async {
    await initialize();

    try {
      await _flutterTts.setVolume(
        volume,
      );

      _currentVolume =
          volume;
    } catch (e) {
      debugPrint(
        'Failed to set volume: $e',
      );

      rethrow;
    }
  }

  // =========================================================
  // GET AVAILABLE VOICES
  // =========================================================

  Future<List<Map<String, dynamic>>>
  getAvailableVoices() async {
    await initialize();

    try {
      final dynamic result =
      await _flutterTts.getVoices;

      if (result is! List) {
        return [];
      }

      final List<Map<String, dynamic>>
      voices = [];

      for (final dynamic voice
      in result) {
        if (voice is Map) {
          voices.add(
            Map<String, dynamic>.from(
              voice,
            ),
          );
        }
      }

      return voices;
    } catch (e) {
      debugPrint(
        'Failed to get TTS voices: $e',
      );

      return [];
    }
  }

  // =========================================================
  // SET VOICE
  // =========================================================

  Future<void> setVoice({
    required String name,
    required String locale,
  }) async {
    await initialize();

    final String cleanName =
    name.trim();

    final String cleanLocale =
    locale.trim();

    if (cleanName.isEmpty ||
        cleanLocale.isEmpty) {
      return;
    }

    try {
      await _flutterTts.setVoice(
        {
          'name': cleanName,
          'locale': cleanLocale,
        },
      );

      // Voice itself also determines locale,
      // so keep current language in sync.
      _currentLanguage =
          cleanLocale;

      debugPrint(
        'TTS voice changed: '
            '$cleanName | $cleanLocale',
      );
    } catch (e) {
      debugPrint(
        'Failed to set TTS voice: $e',
      );

      rethrow;
    }
  }

  // =========================================================
  // USE DEFAULT VOICE
  //
  // IMPORTANT:
  //
  // Old version always returned to en-US.
  //
  // That would cause:
  //
  // Chinese selected
  // → user presses Default Voice
  // → voice suddenly becomes English
  //
  // New behaviour:
  //
  // Chinese selected
  // → Default Voice
  // → default Chinese voice
  //
  // Malay selected
  // → Default Voice
  // → default Malay voice
  // =========================================================

  Future<void> useDefaultVoice() async {
    await initialize();

    try {
      await _flutterTts.setLanguage(
        _currentLanguage,
      );

      debugPrint(
        'Using default TTS voice for: '
            '$_currentLanguage',
      );
    } catch (e) {
      debugPrint(
        'Failed to reset default TTS voice: $e',
      );

      rethrow;
    }
  }

  // =========================================================
  // CHECK LANGUAGE AVAILABLE
  // =========================================================

  Future<bool> isLanguageAvailable(
      String languageCode,
      ) async {
    await initialize();

    try {
      final dynamic result =
      await _flutterTts
          .isLanguageAvailable(
        languageCode,
      );

      if (result is bool) {
        return result;
      }

      if (result is int) {
        // Some Android engines return:
        //
        // 1 = available
        // 0 = unavailable
        return result == 1;
      }

      if (result is String) {
        final String value =
        result
            .trim()
            .toLowerCase();

        return value == 'true' ||
            value == '1';
      }

      return false;
    } catch (e) {
      debugPrint(
        'Failed to check language '
            '$languageCode: $e',
      );

      return false;
    }
  }

  // =========================================================
  // GET AVAILABLE LANGUAGES
  // =========================================================

  Future<List<String>>
  getAvailableLanguages() async {
    await initialize();

    try {
      final dynamic result =
      await _flutterTts
          .getLanguages;

      if (result is! List) {
        return [];
      }

      return result
          .map(
            (language) =>
            language.toString(),
      )
          .where(
            (language) =>
        language
            .trim()
            .isNotEmpty,
      )
          .toList();
    } catch (e) {
      debugPrint(
        'Failed to get TTS languages: $e',
      );

      return [];
    }
  }

  // =========================================================
  // GET DEFAULT ENGINE
  //
  // Useful for debugging Android devices.
  // =========================================================

  Future<String?>
  getDefaultEngine() async {
    await initialize();

    try {
      final dynamic engine =
      await _flutterTts
          .getDefaultEngine;

      return engine?.toString();
    } catch (e) {
      debugPrint(
        'Failed to get default '
            'TTS engine: $e',
      );

      return null;
    }
  }

  // =========================================================
  // GET ENGINES
  //
  // Useful if the phone has:
  // Google TTS
  // Samsung TTS
  // etc.
  // =========================================================

  Future<List<String>>
  getEngines() async {
    await initialize();

    try {
      final dynamic result =
      await _flutterTts
          .getEngines;

      if (result is! List) {
        return [];
      }

      return result
          .map(
            (engine) =>
            engine.toString(),
      )
          .toList();
    } catch (e) {
      debugPrint(
        'Failed to get TTS engines: $e',
      );

      return [];
    }
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  Future<void> dispose() async {
    try {
      await _flutterTts.stop();
    } catch (e) {
      debugPrint(
        'Failed to dispose TTS: $e',
      );
    }
  }
}