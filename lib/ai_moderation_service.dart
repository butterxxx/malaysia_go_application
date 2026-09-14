import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import '../../database/database_link.dart';

class AiModerationResult {
  final double riskScore;
  final String riskLevel;
  final List<String> detectedCategories;
  final String reason;
  final String aiRecommendation;

  const AiModerationResult({
    required this.riskScore,
    required this.riskLevel,
    required this.detectedCategories,
    required this.reason,
    required this.aiRecommendation,
  });

  factory AiModerationResult.fromJson(
      Map<String, dynamic> json,
      ) {
    final rawCategories = json['detected_categories'];

    List<String> categories = [];

    if (rawCategories is List) {
      categories = rawCategories
          .map((item) => item.toString())
          .toList();
    }

    double score = 0;

    final rawScore = json['risk_score'];

    if (rawScore is num) {
      score = rawScore.toDouble();
    } else if (rawScore != null) {
      score = double.tryParse(
        rawScore.toString(),
      ) ??
          0;
    }

    // Accept either 0-1 or 0-100 from Gemini.
    if (score > 1) {
      score = score / 100;
    }

    score = score.clamp(0, 1);

    String level =
        json['risk_level']?.toString().toUpperCase() ?? 'LOW';

    if (!['LOW', 'MEDIUM', 'HIGH'].contains(level)) {
      if (score >= 0.75) {
        level = 'HIGH';
      } else if (score >= 0.40) {
        level = 'MEDIUM';
      } else {
        level = 'LOW';
      }
    }

    return AiModerationResult(
      riskScore: score,
      riskLevel: level,
      detectedCategories: categories,
      reason: json['reason']?.toString() ??
          'No specific reason provided.',
      aiRecommendation:
      json['ai_recommendation']?.toString() ??
          'No recommendation provided.',
    );
  }
}

class AiModerationService {
  static final AiModerationService instance =
  AiModerationService._internal();

  AiModerationService._internal();

  factory AiModerationService() {
    return instance;
  }

  static const String _model =
      'gemini-2.5-flash';

  Future<AiModerationResult> analyseContent({
    required String content,
  }) async {
    final apiKey = dotenv.env['GEMINI_API_KEY'];

    if (apiKey == null || apiKey.trim().isEmpty) {
      throw Exception(
        'GEMINI_API_KEY is missing from the .env file.',
      );
    }

    final prompt = '''
You are an AI moderation assistant for a Malaysian tourism community application.

Analyse the following user-generated content for potential community moderation issues.

Possible categories include:
- harassment
- hate
- threat
- profanity
- sexual
- violence
- spam
- scam
- bullying
- inappropriate
- misinformation
- none

IMPORTANT:
You are assisting an administrator.
You must NOT make a final banning or suspension decision.
Your result is only a recommendation for an administrator.

Return ONLY valid JSON using exactly this structure:

{
  "risk_score": 0.0,
  "risk_level": "LOW",
  "detected_categories": [],
  "reason": "",
  "ai_recommendation": ""
}

Rules for risk_score:
- 0.00 to 0.39 = LOW
- 0.40 to 0.74 = MEDIUM
- 0.75 to 1.00 = HIGH

Risk level must be exactly:
LOW, MEDIUM, or HIGH.

Content to analyse:
$content
''';

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/'
          'v1beta/models/$_model:generateContent'
          '?key=$apiKey',
    );

    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'contents': [
          {
            'parts': [
              {
                'text': prompt,
              }
            ]
          }
        ],
        'generationConfig': {
          'temperature': 0.1,
          'responseMimeType': 'application/json',
        },
      }),
    );

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      throw Exception(
        'Gemini API error ${response.statusCode}: '
            '${response.body}',
      );
    }

    final decoded =
    jsonDecode(response.body) as Map<String, dynamic>;

    final candidates =
    decoded['candidates'] as List?;

    if (candidates == null || candidates.isEmpty) {
      throw Exception(
        'Gemini did not return a moderation result.',
      );
    }

    final firstCandidate =
    candidates.first as Map<String, dynamic>;

    final contentObject =
    firstCandidate['content'] as Map<String, dynamic>?;

    final parts =
    contentObject?['parts'] as List?;

    if (parts == null || parts.isEmpty) {
      throw Exception(
        'Gemini returned an empty moderation response.',
      );
    }

    final firstPart =
    parts.first as Map<String, dynamic>;

    var text = firstPart['text']?.toString() ?? '';

    text = text.trim();

    // Remove markdown JSON fences if Gemini returns them.
    text = text
        .replaceFirst(
      RegExp(r'^```json\s*'),
      '',
    )
        .replaceFirst(
      RegExp(r'^```\s*'),
      '',
    )
        .replaceFirst(
      RegExp(r'\s*```$'),
      '',
    )
        .trim();

    final resultJson =
    jsonDecode(text) as Map<String, dynamic>;

    return AiModerationResult.fromJson(
      resultJson,
    );
  }

  Future<void> saveModerationResult({
    required String userId,
    required String? contentId,
    required String contentType,
    required String contentText,
    required AiModerationResult result,
  }) async {
    await DatabaseLink.client
        .from('ai_moderation')
        .insert({
      'user_id': userId,
      'content_id': contentId,
      'content_type': contentType,
      'content_text': contentText,
      'risk_score': result.riskScore,
      'risk_level': result.riskLevel,
      'detected_categories':
      result.detectedCategories,
      'reason': result.reason,
      'ai_recommendation':
      result.aiRecommendation,
      'created_at':
      DateTime.now().toIso8601String(),
    });
  }

  Future<AiModerationResult> analyseAndSave({
    required String userId,
    required String? contentId,
    required String contentType,
    required String contentText,
  }) async {
    final result = await analyseContent(
      content: contentText,
    );

    await saveModerationResult(
      userId: userId,
      contentId: contentId,
      contentType: contentType,
      contentText: contentText,
      result: result,
    );

    return result;
  }
}