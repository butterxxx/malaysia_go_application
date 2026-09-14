import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import 'database/database_link.dart';

class AiModerationResult {
  final String contentId;
  final String contentType;
  final String contentText;
  final double riskScore;
  final String riskLevel;
  final List<String> detectedCategories;
  final String reason;
  final String aiRecommendation;

  AiModerationResult({
    required this.contentId,
    required this.contentType,
    required this.contentText,
    required this.riskScore,
    required this.riskLevel,
    required this.detectedCategories,
    required this.reason,
    required this.aiRecommendation,
  });

  factory AiModerationResult.fromJson(
      Map<String, dynamic> json, {
        required String contentId,
        required String contentType,
        required String contentText,
      }) {
    double score = 0;

    final rawScore = json['risk_score'];

    if (rawScore is num) {
      score = rawScore.toDouble();
    } else if (rawScore is String) {
      score = double.tryParse(rawScore) ?? 0;
    }

    score = score.clamp(0.0, 1.0);

    final categories = <String>[];

    final rawCategories = json['detected_categories'];

    if (rawCategories is List) {
      for (final item in rawCategories) {
        categories.add(item.toString());
      }
    }

    return AiModerationResult(
      contentId: contentId,
      contentType: contentType,
      contentText: contentText,
      riskScore: score,
      riskLevel:
      (json['risk_level'] ?? 'LOW').toString().toUpperCase(),
      detectedCategories: categories,
      reason: (json['reason'] ?? '').toString(),
      aiRecommendation:
      (json['ai_recommendation'] ?? '').toString(),
    );
  }
}

class UserBehaviourAnalysis {
  final String overallUserRisk;
  final double behaviourScore;
  final String behaviourSummary;
  final List<String> behaviourCategories;
  final String recommendedAdminAction;

  final List<AiModerationResult> postResults;
  final List<AiModerationResult> commentResults;

  UserBehaviourAnalysis({
    required this.overallUserRisk,
    required this.behaviourScore,
    required this.behaviourSummary,
    required this.behaviourCategories,
    required this.recommendedAdminAction,
    required this.postResults,
    required this.commentResults,
  });
}

class AiModerationService {
  static const String _model = 'gemini-3.6-flash';

  Future<UserBehaviourAnalysis> analyseUserBehaviour({
    required String userId,
    required Map<String, dynamic> profile,
    required List<Map<String, dynamic>> posts,
    required List<Map<String, dynamic>> comments,
    required List<Map<String, dynamic>> moderationHistory,
    required List<Map<String, dynamic>> checkins,
    required List<Map<String, dynamic>> eventAttendance,
    required List<Map<String, dynamic>> trips,
  }) async {
    final apiKey = dotenv.env['GEMINI_API_KEY'];

    if (apiKey == null || apiKey.trim().isEmpty) {
      throw Exception(
        'GEMINI_API_KEY is missing from the .env file.',
      );
    }

    final postData = posts.map((post) {
      return {
        'id': post['id']?.toString(),
        'title': post['title']?.toString() ?? '',
        'content': post['content']?.toString() ?? '',
        'status': post['status']?.toString(),
        'visibility': post['visibility']?.toString(),
        'is_deleted': post['is_deleted'] == true,
        'location_name': post['location_name']?.toString(),
        'created_at': post['created_at']?.toString(),
        'updated_at': post['updated_at']?.toString(),
      };
    }).toList();

    final commentData = comments.map((comment) {
      return {
        'id': comment['id']?.toString(),
        'post_id': comment['post_id']?.toString(),
        'content': comment['content']?.toString() ?? '',
        'status': comment['status']?.toString(),
        'is_deleted': comment['is_deleted'] == true,
        'created_at': comment['created_at']?.toString(),
        'updated_at': comment['updated_at']?.toString(),
      };
    }).toList();

    final previousModeration = moderationHistory.map((item) {
      return {
        'content_id': item['content_id']?.toString(),
        'content_type': item['content_type']?.toString(),
        'risk_score': item['risk_score'],
        'risk_level': item['risk_level']?.toString(),
        'detected_categories': item['detected_categories'],
        'reason': item['reason']?.toString(),
        'admin_action': item['admin_action']?.toString(),
        'reviewed_by': item['reviewed_by']?.toString(),
        'reviewed_at': item['reviewed_at']?.toString(),
        'created_at': item['created_at']?.toString(),
      };
    }).toList();

    final checkinData = checkins.map((checkin) {
      return {
        'id': checkin['id']?.toString(),
        'place_id': checkin['place_id']?.toString(),
        'distance_from_place_m':
        checkin['distance_from_place_m'],
        'verification_method':
        checkin['verification_method']?.toString(),
        'checked_in_at':
        checkin['checked_in_at']?.toString(),
      };
    }).toList();

    final attendanceData = eventAttendance.map((attendance) {
      return {
        'id': attendance['id']?.toString(),
        'event_id': attendance['event_id']?.toString(),
        'distance_meters': attendance['distance_meters'],
        'status': attendance['status']?.toString(),
        'checked_in_at':
        attendance['checked_in_at']?.toString(),
      };
    }).toList();

    final tripData = trips.map((trip) {
      return {
        'id': trip['id']?.toString(),
        'trip_name': trip['trip_name']?.toString(),
        'destination_city':
        trip['destination_city']?.toString(),
        'destination_state':
        trip['destination_state']?.toString(),
        'duration_days': trip['duration_days'],
        'travel_style':
        trip['travel_style']?.toString(),
        'status': trip['status']?.toString(),
        'trip_status':
        trip['trip_status']?.toString(),
        'is_deleted': trip['is_deleted'] == true,
        'created_at':
        trip['created_at']?.toString(),
      };
    }).toList();

    final prompt = '''
You are an AI moderation assistant for a Malaysian tourism community application.

Your task is to analyse the user's OVERALL COMMUNITY BEHAVIOUR.

The AI must distinguish normal tourism behaviour from genuinely concerning behaviour.

IMPORTANT RULES:

- Checking in at many tourist attractions is NORMAL.
- Attending many events is NORMAL.
- Creating many trips is NORMAL.
- Having high XP is NORMAL.
- Having many comments is NOT automatically suspicious.
- Travelling frequently is NOT a moderation violation.
- Frequent activity should only be considered relevant when combined with suspicious behaviour.
- Do not infer malicious behaviour from travel frequency alone.
- Do not make decisions based on protected or sensitive personal characteristics.
- AI provides recommendations only.
- A human administrator makes the final decision.
- Do not recommend punishment merely because a user is highly active.
- Analyse actual content when determining moderation risk.

Potential concerning patterns include:

- repeated harassment
- targeted insults
- threats
- hate or abusive content
- scams
- fraud-like behaviour
- repeated spam
- repeated promotional abuse
- suspicious repetitive comments
- repeated content that was previously flagged
- repeated content that administrators previously hid/deleted
- attempts to manipulate or abuse the community

Analyse:

1. Individual posts
2. Individual comments
3. Previous AI moderation history
4. User travel/check-in behaviour as CONTEXT
5. Event attendance as CONTEXT
6. Trip creation/history as CONTEXT
7. Whether the overall activity shows a repeated problematic pattern

Return ONLY valid JSON.

Required JSON format:

{
  "overall_user_risk": "LOW",
  "behaviour_score": 0.0,
  "behaviour_summary": "",
  "behaviour_categories": [],
  "recommended_admin_action": "",
  "posts": [],
  "comments": []
}

Risk levels:

- LOW
- MEDIUM
- HIGH

Behaviour score:

0.0 = no concerning behaviour
1.0 = very concerning repeated behaviour

For posts:

{
  "content_id": "",
  "risk_score": 0.0,
  "risk_level": "LOW",
  "detected_categories": [],
  "reason": "",
  "ai_recommendation": ""
}

For comments:

{
  "content_id": "",
  "risk_score": 0.0,
  "risk_level": "LOW",
  "detected_categories": [],
  "reason": "",
  "ai_recommendation": ""
}

USER PROFILE:
${jsonEncode({
      'user_id': userId,
      'role': profile['role'],
      'is_active': profile['is_active'],
      'xp': profile['xp'],
      'points': profile['points'],
      'ai_flag_count': profile['ai_flag_count'],
      'created_at': profile['created_at'],
    })}

USER POSTS:
${jsonEncode(postData)}

USER COMMENTS:
${jsonEncode(commentData)}

PREVIOUS AI MODERATION HISTORY:
${jsonEncode(previousModeration)}

TRAVEL CHECK-IN HISTORY:
${jsonEncode(checkinData)}

EVENT ATTENDANCE:
${jsonEncode(attendanceData)}

TRIP HISTORY:
${jsonEncode(tripData)}
''';

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/'
          'v1beta/models/$_model:generateContent?key=$apiKey',
    );

    final body = jsonEncode({
      'contents': [
        {
          'parts': [
            {
              'text': prompt,
            },
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.1,
        'responseMimeType': 'application/json',
      },
    });

    http.Response response;

    int attempt = 0;

    while (true) {
      attempt++;

      response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
        },
        body: body,
      );

      if (response.statusCode == 200) {
        break;
      }

      if ((response.statusCode == 429 ||
          response.statusCode == 503) &&
          attempt < 4) {
        final waitSeconds = attempt * 5;

        print(
          'Gemini ${response.statusCode}. '
              'Retrying in $waitSeconds seconds...',
        );

        await Future.delayed(
          Duration(seconds: waitSeconds),
        );

        continue;
      }

      print(
        'Gemini API error ${response.statusCode}: '
            '${response.body}',
      );

      throw Exception(
        'Gemini API error ${response.statusCode}: '
            '${response.body}',
      );
    }

    final responseData =
    jsonDecode(response.body) as Map<String, dynamic>;

    final candidates =
    responseData['candidates'] as List<dynamic>?;

    if (candidates == null || candidates.isEmpty) {
      throw Exception(
        'Gemini returned no candidates.',
      );
    }

    final candidate =
    candidates.first as Map<String, dynamic>;

    final content =
    candidate['content'] as Map<String, dynamic>?;

    final parts =
    content?['parts'] as List<dynamic>?;

    if (parts == null || parts.isEmpty) {
      throw Exception(
        'Gemini returned an empty response.',
      );
    }

    String text = '';

    for (final part in parts) {
      if (part is Map<String, dynamic>) {
        final partText = part['text'];

        if (partText != null) {
          text += partText.toString();
        }
      }
    }

    if (text.trim().isEmpty) {
      throw Exception(
        'Gemini returned empty text.',
      );
    }

    text = _cleanJson(text);

    final jsonResult =
    jsonDecode(text) as Map<String, dynamic>;

    final overallRisk =
    (jsonResult['overall_user_risk'] ?? 'LOW')
        .toString()
        .toUpperCase();

    double behaviourScore = 0;

    final rawBehaviourScore =
    jsonResult['behaviour_score'];

    if (rawBehaviourScore is num) {
      behaviourScore = rawBehaviourScore.toDouble();
    } else if (rawBehaviourScore is String) {
      behaviourScore =
          double.tryParse(rawBehaviourScore) ?? 0;
    }

    behaviourScore =
        behaviourScore.clamp(0.0, 1.0);

    final categories = <String>[];

    final rawCategories =
    jsonResult['behaviour_categories'];

    if (rawCategories is List) {
      for (final item in rawCategories) {
        categories.add(item.toString());
      }
    }

    final postResults =
    <AiModerationResult>[];

    final commentResults =
    <AiModerationResult>[];

    final postJson = jsonResult['posts'];

    if (postJson is List) {
      for (final item in postJson) {
        if (item is! Map<String, dynamic>) {
          continue;
        }

        final contentId =
            item['content_id']?.toString() ?? '';

        if (contentId.isEmpty) {
          continue;
        }

        final matchingPost = posts.firstWhere(
              (post) =>
          post['id']?.toString() == contentId,
          orElse: () => <String, dynamic>{},
        );

        final contentText =
            matchingPost['content']?.toString() ?? '';

        postResults.add(
          AiModerationResult.fromJson(
            item,
            contentId: contentId,
            contentType: 'post',
            contentText: contentText,
          ),
        );
      }
    }

    final commentJson =
    jsonResult['comments'];

    if (commentJson is List) {
      for (final item in commentJson) {
        if (item is! Map<String, dynamic>) {
          continue;
        }

        final contentId =
            item['content_id']?.toString() ?? '';

        if (contentId.isEmpty) {
          continue;
        }

        final matchingComment = comments.firstWhere(
              (comment) =>
          comment['id']?.toString() == contentId,
          orElse: () => <String, dynamic>{},
        );

        final contentText =
            matchingComment['content']?.toString() ?? '';

        commentResults.add(
          AiModerationResult.fromJson(
            item,
            contentId: contentId,
            contentType: 'comment',
            contentText: contentText,
          ),
        );
      }
    }

    return UserBehaviourAnalysis(
      overallUserRisk: overallRisk,
      behaviourScore: behaviourScore,
      behaviourSummary:
      (jsonResult['behaviour_summary'] ?? '')
          .toString(),
      behaviourCategories: categories,
      recommendedAdminAction:
      (jsonResult['recommended_admin_action'] ?? '')
          .toString(),
      postResults: postResults,
      commentResults: commentResults,
    );
  }

  Future<void> saveModerationResult({
    required String userId,
    required AiModerationResult result,
  }) async {
    await DatabaseLink.client
        .from('ai_moderation')
        .insert({
      'user_id': userId,
      'content_id': result.contentId,
      'content_type': result.contentType,
      'content_text': result.contentText,
      'risk_score': result.riskScore,
      'risk_level': result.riskLevel,
      'detected_categories':
      result.detectedCategories,
      'reason': result.reason,
      'ai_recommendation':
      result.aiRecommendation,
    });
  }

  Future<void> saveAllResults({
    required String userId,
    required UserBehaviourAnalysis analysis,
  }) async {
    final rows = <Map<String, dynamic>>[];

    for (final result in analysis.postResults) {
      rows.add({
        'user_id': userId,
        'content_id': result.contentId,
        'content_type': 'post',
        'content_text': result.contentText,
        'risk_score': result.riskScore,
        'risk_level': result.riskLevel,
        'detected_categories':
        result.detectedCategories,
        'reason': result.reason,
        'ai_recommendation':
        result.aiRecommendation,
      });
    }

    for (final result in analysis.commentResults) {
      rows.add({
        'user_id': userId,
        'content_id': result.contentId,
        'content_type': 'comment',
        'content_text': result.contentText,
        'risk_score': result.riskScore,
        'risk_level': result.riskLevel,
        'detected_categories':
        result.detectedCategories,
        'reason': result.reason,
        'ai_recommendation':
        result.aiRecommendation,
      });
    }

    if (rows.isEmpty) {
      return;
    }

    await DatabaseLink.client
        .from('ai_moderation')
        .insert(rows);
  }

  String _cleanJson(String text) {
    text = text.trim();

    if (text.startsWith('```json')) {
      text = text.substring(7);
    } else if (text.startsWith('```')) {
      text = text.substring(3);
    }

    if (text.endsWith('```')) {
      text = text.substring(
        0,
        text.length - 3,
      );
    }

    return text.trim();
  }

  static String extractText(
      Map<String, dynamic> item,
      ) {
    final value = item['content'];

    if (value != null) {
      return value.toString();
    }

    return '';
  }
}