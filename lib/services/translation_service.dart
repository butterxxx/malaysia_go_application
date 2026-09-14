import 'package:flutter/foundation.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';

class TranslationService {
  // =========================================================
  // MODEL MANAGER
  // =========================================================

  final OnDeviceTranslatorModelManager _modelManager =
      OnDeviceTranslatorModelManager();

  // =========================================================
  // CURRENT TRANSLATOR
  // =========================================================

  OnDeviceTranslator? _translator;

  TranslateLanguage? _currentSourceLanguage;

  TranslateLanguage? _currentTargetLanguage;

  // =========================================================
  // SUPPORTED LANGUAGES FOR MALAYSIA GO
  // =========================================================

  static const Map<String, String> supportedLanguages = {
    'en': 'English',
    'ms': 'Bahasa Melayu',
    'zh': '中文',
  };

  // =========================================================
  // GET LANGUAGE DISPLAY NAME
  // =========================================================

  String getLanguageName(String languageCode) {
    return supportedLanguages[languageCode] ?? languageCode;
  }

  // =========================================================
  // CONVERT APP LANGUAGE CODE
  // TO ML KIT TRANSLATE LANGUAGE
  // =========================================================

  TranslateLanguage getTranslateLanguage(String languageCode) {
    switch (languageCode.toLowerCase()) {
      case 'en':
        return TranslateLanguage.english;

      case 'ms':
        return TranslateLanguage.malay;

      case 'zh':
        return TranslateLanguage.chinese;

      default:
        return TranslateLanguage.english;
    }
  }

  // =========================================================
  // CHECK WHETHER A LANGUAGE MODEL
  // HAS ALREADY BEEN DOWNLOADED
  // =========================================================

  Future<bool> isModelDownloaded(String languageCode) async {
    try {
      final TranslateLanguage language = getTranslateLanguage(languageCode);

      return await _modelManager.isModelDownloaded(language.bcpCode);
    } catch (e) {
      debugPrint(
        'Translation model check failed '
        'for $languageCode: $e',
      );

      return false;
    }
  }

  // =========================================================
  // DOWNLOAD A LANGUAGE MODEL
  //
  // By default ML Kit prefers Wi-Fi.
  // Set wifiOnly = false if you also want
  // mobile data downloads to be allowed.
  // =========================================================

  Future<bool> downloadLanguageModel(
    String languageCode, {
    bool wifiOnly = false,
  }) async {
    try {
      final TranslateLanguage language = getTranslateLanguage(languageCode);

      final bool alreadyDownloaded = await _modelManager.isModelDownloaded(
        language.bcpCode,
      );

      if (alreadyDownloaded) {
        debugPrint(
          'Translation model already downloaded: '
          '$languageCode',
        );

        return true;
      }

      debugPrint(
        'Downloading translation model: '
        '$languageCode',
      );

      final bool result = await _modelManager.downloadModel(
        language.bcpCode,
        isWifiRequired: wifiOnly,
      );

      debugPrint(
        'Translation model download result '
        'for $languageCode: $result',
      );

      return result;
    } catch (e) {
      debugPrint(
        'Failed to download translation model '
        'for $languageCode: $e',
      );

      return false;
    }
  }

  // =========================================================
  // ENSURE BOTH SOURCE AND TARGET
  // LANGUAGE MODELS ARE AVAILABLE
  // =========================================================

  Future<bool> ensureModelsDownloaded({
    required String sourceLanguageCode,
    required String targetLanguageCode,
  }) async {
    try {
      final bool sourceReady = await downloadLanguageModel(sourceLanguageCode);

      if (!sourceReady) {
        return false;
      }

      final bool targetReady = await downloadLanguageModel(targetLanguageCode);

      return targetReady;
    } catch (e) {
      debugPrint('Unable to prepare translation models: $e');

      return false;
    }
  }

  // =========================================================
  // TRANSLATE TEXT
  // =========================================================

  Future<String> translateText({
    required String text,
    required String sourceLanguageCode,
    required String targetLanguageCode,
  }) async {
    final String cleanText = text.trim();

    if (cleanText.isEmpty) {
      return '';
    }

    // ---------------------------------------------------------
    // SAME LANGUAGE
    //
    // No translation needed.
    // ---------------------------------------------------------

    if (sourceLanguageCode.toLowerCase() == targetLanguageCode.toLowerCase()) {
      return cleanText;
    }

    try {
      final TranslateLanguage sourceLanguage = getTranslateLanguage(
        sourceLanguageCode,
      );

      final TranslateLanguage targetLanguage = getTranslateLanguage(
        targetLanguageCode,
      );

      // -------------------------------------------------------
      // Ensure required ML Kit language models
      // are available on the device.
      // -------------------------------------------------------

      final bool modelsReady = await ensureModelsDownloaded(
        sourceLanguageCode: sourceLanguageCode,
        targetLanguageCode: targetLanguageCode,
      );

      if (!modelsReady) {
        throw Exception(
          'Required translation language model '
          'could not be downloaded.',
        );
      }

      // -------------------------------------------------------
      // Recreate translator only when language pair changes.
      // -------------------------------------------------------

      final bool languagePairChanged =
          _currentSourceLanguage != sourceLanguage ||
          _currentTargetLanguage != targetLanguage;

      if (_translator == null || languagePairChanged) {
        await _closeTranslator();

        _translator = OnDeviceTranslator(
          sourceLanguage: sourceLanguage,
          targetLanguage: targetLanguage,
        );

        _currentSourceLanguage = sourceLanguage;

        _currentTargetLanguage = targetLanguage;
      }

      // -------------------------------------------------------
      // Translate
      // -------------------------------------------------------

      final String translatedText = await _translator!.translateText(cleanText);

      debugPrint(
        'Translation completed: '
        '$sourceLanguageCode -> $targetLanguageCode',
      );

      return translatedText;
    } catch (e) {
      debugPrint(
        'Translation failed '
        '$sourceLanguageCode -> '
        '$targetLanguageCode: $e',
      );

      rethrow;
    }
  }

  // =========================================================
  // TRANSLATE MULTIPLE TEXTS
  //
  // Useful later for translating:
  // title + description
  // or all timeline chapters.
  // =========================================================

  Future<List<String>> translateTexts({
    required List<String> texts,
    required String sourceLanguageCode,
    required String targetLanguageCode,
  }) async {
    final List<String> results = [];

    for (final String text in texts) {
      final String translated = await translateText(
        text: text,
        sourceLanguageCode: sourceLanguageCode,
        targetLanguageCode: targetLanguageCode,
      );

      results.add(translated);
    }

    return results;
  }

  // =========================================================
  // DELETE LANGUAGE MODEL
  //
  // Optional.
  // Useful if later you add a settings page
  // where users can remove downloaded languages.
  // =========================================================

  Future<bool> deleteLanguageModel(String languageCode) async {
    try {
      final TranslateLanguage language = getTranslateLanguage(languageCode);

      final bool result = await _modelManager.deleteModel(language.bcpCode);

      debugPrint(
        'Translation model deleted '
        '$languageCode: $result',
      );

      return result;
    } catch (e) {
      debugPrint(
        'Failed to delete translation model '
        '$languageCode: $e',
      );

      return false;
    }
  }

  // =========================================================
  // CLOSE TRANSLATOR
  // =========================================================

  Future<void> _closeTranslator() async {
    if (_translator == null) {
      return;
    }

    try {
      await _translator!.close();
    } catch (e) {
      debugPrint('Failed to close translator: $e');
    }

    _translator = null;

    _currentSourceLanguage = null;

    _currentTargetLanguage = null;
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  Future<void> dispose() async {
    await _closeTranslator();
  }
}