import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/travel_qna_model.dart';


// =============================================================
// AI RESULT
// =============================================================

class TravelQnaAiResult {
  final List<String> categories;
  final String answer;

  const TravelQnaAiResult({
    required this.categories,
    required this.answer,
  });
}


// =============================================================
// CONTROLLER
// =============================================================

class TravelQnaController {
  final SupabaseClient supabase =
      Supabase.instance.client;

  // =========================================================
  // Q&A CATEGORIES
  //
  // Same shared categories used by PreferenceService.
  // =========================================================

  static const List<String> categories = [
    'All',
    'Heritage',
    'Festivals',
    'Arts',
    'Workshops',
    'Performances',
    'Sports',
  ];

  static const List<String> aiCategories = [
    'Heritage',
    'Festivals',
    'Arts',
    'Workshops',
    'Performances',
    'Sports',
  ];

  // =========================================================
  // CURRENT USER
  // =========================================================

  String? get currentUserId =>
      supabase.auth.currentUser?.id;

  // =========================================================
  // AI - ANALYSE QUESTION
  //
  // Calls Supabase Edge Function:
  // travel-qna-ai
  //
  // Returns:
  //
  // {
  //   "categories": ["Arts", "Festivals"],
  //   "answer": "..."
  // }
  // =========================================================

  Future<TravelQnaAiResult> analyzeQuestionWithAi(
      String question,
      ) async {
    final cleanedQuestion =
    question.trim();

    if (cleanedQuestion.isEmpty) {
      throw Exception(
        'Question cannot be empty.',
      );
    }

    if (cleanedQuestion.length < 8) {
      throw Exception(
        'Please enter a more complete travel question.',
      );
    }

    final response =
    await supabase.functions.invoke(
      'travel-qna-ai',
      body: {
        'question': cleanedQuestion,
      },
    );

    final dynamic rawData =
        response.data;

    if (rawData == null) {
      throw Exception(
        'AI did not return a response.',
      );
    }

    if (rawData is! Map) {
      throw Exception(
        'Invalid AI response.',
      );
    }

    final Map<String, dynamic> data =
    Map<String, dynamic>.from(
      rawData,
    );

    // =====================================================
    // EDGE FUNCTION ERROR
    // =====================================================

    if (data['error'] != null) {
      throw Exception(
        data['error'].toString(),
      );
    }

    // =====================================================
    // CATEGORIES
    // =====================================================

    final dynamic rawCategories =
    data['categories'];

    final List<String> detectedCategories =
    [];

    if (rawCategories is List) {
      for (final dynamic item
      in rawCategories) {
        final String category =
        item.toString().trim();

        if (category.isEmpty) {
          continue;
        }

        // Only accept categories used by the app.
        if (!aiCategories.contains(
          category,
        )) {
          continue;
        }

        // Avoid duplicate categories.
        if (!detectedCategories.contains(
          category,
        )) {
          detectedCategories.add(
            category,
          );
        }
      }
    }

    // Same fallback logic as PreferenceService.
    if (detectedCategories.isEmpty) {
      detectedCategories.add(
        'Heritage',
      );
    }

    // =====================================================
    // AI ANSWER
    // =====================================================

    final String answer =
        data['answer']
            ?.toString()
            .trim() ??
            '';

    if (answer.isEmpty) {
      throw Exception(
        'AI did not generate an answer.',
      );
    }

    return TravelQnaAiResult(
      categories:
      detectedCategories,
      answer:
      answer,
    );
  }

  // =========================================================
  // GET QUESTIONS
  // =========================================================

  Future<List<TravelQuestion>> getQuestions({
    String category = 'All',
    bool onlyMine = false,
    String search = '',
  }) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    dynamic query =
    supabase
        .from(
      'travel_questions',
    )
        .select('''
              id,
              user_id,
              content,
              category,
              status,
              created_at,
              updated_at,
              is_deleted,
              deleted_at,
              profiles(
                full_name,
                avatar_url
              ),
              travel_answers(count)
            ''')
        .eq(
      'is_deleted',
      false,
    );

    // =====================================================
    // MY QUESTIONS
    // =====================================================

    if (onlyMine) {
      query =
          query.eq(
            'user_id',
            user.id,
          );
    }

    // =====================================================
    // CATEGORY FILTER
    //
    // Category can contain:
    // Arts, Festivals
    //
    // Therefore do not use:
    // .eq('category', category)
    // =====================================================

    if (category != 'All') {
      query =
          query.ilike(
            'category',
            '%${category.trim()}%',
          );
    }

    // =====================================================
    // SEARCH
    // =====================================================

    if (search.trim().isNotEmpty) {
      query =
          query.ilike(
            'content',
            '%${search.trim()}%',
          );
    }

    final response =
    await query.order(
      'created_at',
      ascending: false,
    );

    return (response as List)
        .map(
          (item) =>
          TravelQuestion.fromJson(
            Map<String, dynamic>.from(
              item,
            ),
          ),
    )
        .toList();
  }

  // =========================================================
  // GET ONE QUESTION
  // =========================================================

  Future<TravelQuestion> getQuestionById(
      String questionId,
      ) async {
    final response =
    await supabase
        .from(
      'travel_questions',
    )
        .select('''
              id,
              user_id,
              content,
              category,
              status,
              created_at,
              updated_at,
              is_deleted,
              deleted_at,
              profiles(
                full_name,
                avatar_url
              ),
              travel_answers(count)
            ''')
        .eq(
      'id',
      questionId,
    )
        .eq(
      'is_deleted',
      false,
    )
        .single();

    return TravelQuestion.fromJson(
      response,
    );
  }

  // =========================================================
  // CREATE QUESTION
  //
  // 1. User enters question.
  // 2. Gemini detects categories.
  // 3. Gemini generates answer.
  // 4. Save question.
  // 5. Save AI answer.
  // =========================================================

  Future<String> createQuestion({
    required String content,
  }) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    final String cleanedContent =
    content.trim();

    if (cleanedContent.isEmpty) {
      throw Exception(
        'Please enter your travel question.',
      );
    }

    if (cleanedContent.length < 8) {
      throw Exception(
        'Please enter a more complete travel question.',
      );
    }

    // =====================================================
    // AI CATEGORY + AI ANSWER
    // =====================================================

    final TravelQnaAiResult aiResult =
    await analyzeQuestionWithAi(
      cleanedContent,
    );

    // Example:
    //
    // Arts, Festivals
    //
    final String categoryText =
    aiResult.categories.join(
      ', ',
    );

    // =====================================================
    // INSERT QUESTION
    // =====================================================

    final response =
    await supabase
        .from(
      'travel_questions',
    )
        .insert({
      'user_id':
      user.id,

      'content':
      cleanedContent,

      'category':
      categoryText,

      'status':
      'open',

      'is_deleted':
      false,

      'deleted_at':
      null,
    })
        .select()
        .single();

    final String questionId =
    response['id']
        .toString();

    // =====================================================
    // INSERT AI ANSWER
    // =====================================================

    try {
      await supabase
          .from(
        'travel_ai_answers',
      )
          .insert({
        'question_id':
        questionId,

        'content':
        aiResult.answer,
      });
    } catch (e) {
      // If AI answer cannot be stored, remove the newly created
      // question so we do not leave an incomplete Q&A record.
      await supabase
          .from(
        'travel_questions',
      )
          .delete()
          .eq(
        'id',
        questionId,
      )
          .eq(
        'user_id',
        user.id,
      );

      rethrow;
    }

    return questionId;
  }

  // =========================================================
  // UPDATE QUESTION
  //
  // Editing the question causes:
  //
  // - category to be detected again
  // - AI answer to be generated again
  // =========================================================

  Future<void> updateQuestion({
    required String questionId,
    required String content,
  }) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    final String cleanedContent =
    content.trim();

    if (cleanedContent.isEmpty) {
      throw Exception(
        'Question cannot be empty.',
      );
    }

    if (cleanedContent.length < 8) {
      throw Exception(
        'Please enter a more complete travel question.',
      );
    }

    // =====================================================
    // VERIFY QUESTION OWNER
    // =====================================================

    final existingQuestion =
    await supabase
        .from(
      'travel_questions',
    )
        .select(
      'id, user_id, is_deleted',
    )
        .eq(
      'id',
      questionId,
    )
        .maybeSingle();

    if (existingQuestion == null) {
      throw Exception(
        'Question not found.',
      );
    }

    if (existingQuestion['user_id']
        ?.toString() !=
        user.id) {
      throw Exception(
        'You can only edit your own question.',
      );
    }

    if (existingQuestion['is_deleted'] ==
        true) {
      throw Exception(
        'This question is no longer available.',
      );
    }

    // =====================================================
    // GENERATE NEW AI ANALYSIS
    // =====================================================

    final TravelQnaAiResult aiResult =
    await analyzeQuestionWithAi(
      cleanedContent,
    );

    final String categoryText =
    aiResult.categories.join(
      ', ',
    );

    final String now =
    DateTime.now()
        .toUtc()
        .toIso8601String();

    // =====================================================
    // UPDATE QUESTION
    // =====================================================

    await supabase
        .from(
      'travel_questions',
    )
        .update({
      'content':
      cleanedContent,

      'category':
      categoryText,

      'updated_at':
      now,
    })
        .eq(
      'id',
      questionId,
    )
        .eq(
      'user_id',
      user.id,
    )
        .eq(
      'is_deleted',
      false,
    );

    // =====================================================
    // UPDATE / CREATE AI ANSWER
    //
    // travel_ai_answers.question_id must be UNIQUE.
    // =====================================================

    await supabase
        .from(
      'travel_ai_answers',
    )
        .upsert(
      {
        'question_id':
        questionId,

        'content':
        aiResult.answer,
      },
      onConflict:
      'question_id',
    );
  }

  // =========================================================
  // GET AI ANSWER
  // =========================================================

  Future<TravelAiAnswer?> getAiAnswer(
      String questionId,
      ) async {
    final response =
    await supabase
        .from(
      'travel_ai_answers',
    )
        .select(
      '''
              id,
              question_id,
              content,
              created_at
              ''',
    )
        .eq(
      'question_id',
      questionId,
    )
        .maybeSingle();

    if (response == null) {
      return null;
    }

    return TravelAiAnswer.fromJson(
      Map<String, dynamic>.from(
        response,
      ),
    );
  }

  // =========================================================
  // MARK QUESTION RESOLVED / OPEN
  // =========================================================

  Future<void> updateQuestionStatus({
    required String questionId,
    required String status,
  }) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    if (status != 'open' &&
        status != 'resolved') {
      throw Exception(
        'Invalid question status.',
      );
    }

    await supabase
        .from(
      'travel_questions',
    )
        .update({
      'status':
      status,

      'updated_at':
      DateTime.now()
          .toUtc()
          .toIso8601String(),
    })
        .eq(
      'id',
      questionId,
    )
        .eq(
      'user_id',
      user.id,
    )
        .eq(
      'is_deleted',
      false,
    );
  }

  // =========================================================
  // SOFT DELETE QUESTION
  //
  // Question record remains in database.
  // Existing human answers and AI answer remain linked.
  // =========================================================

  Future<void> deleteQuestion(
      String questionId,
      ) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    final question =
    await supabase
        .from(
      'travel_questions',
    )
        .select(
      'id, user_id, is_deleted',
    )
        .eq(
      'id',
      questionId,
    )
        .maybeSingle();

    if (question == null) {
      throw Exception(
        'Question not found.',
      );
    }

    if (question['user_id']
        ?.toString() !=
        user.id) {
      throw Exception(
        'You can only delete your own question.',
      );
    }

    if (question['is_deleted'] ==
        true) {
      return;
    }

    final String now =
    DateTime.now()
        .toUtc()
        .toIso8601String();

    await supabase
        .from(
      'travel_questions',
    )
        .update({
      'is_deleted':
      true,

      'deleted_at':
      now,

      'updated_at':
      now,
    })
        .eq(
      'id',
      questionId,
    )
        .eq(
      'user_id',
      user.id,
    )
        .eq(
      'is_deleted',
      false,
    );
  }

  // =========================================================
  // GET HUMAN ANSWERS
  //
  // AI answer is stored separately in travel_ai_answers,
  // therefore it is not included here.
  // =========================================================

  Future<List<TravelAnswer>> getAnswers(
      String questionId,
      ) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    final response =
    await supabase
        .from(
      'travel_answers',
    )
        .select('''
              id,
              question_id,
              user_id,
              content,
              created_at,
              updated_at,
              profiles(
                full_name,
                avatar_url
              ),
              travel_answer_likes(
                id,
                user_id
              )
            ''')
        .eq(
      'question_id',
      questionId,
    )
        .order(
      'created_at',
      ascending: true,
    );

    final List<TravelAnswer> answers =
    (response as List)
        .map(
          (item) =>
          TravelAnswer.fromJson(
            Map<String, dynamic>.from(
              item,
            ),
            currentUserId:
            user.id,
          ),
    )
        .toList();

    // =====================================================
    // HELPFUL ANSWERS FIRST
    // =====================================================

    answers.sort(
          (
          TravelAnswer a,
          TravelAnswer b,
          ) =>
          b.helpfulCount.compareTo(
            a.helpfulCount,
          ),
    );

    return answers;
  }

  // =========================================================
  // CREATE HUMAN ANSWER
  //
  // USER CANNOT ANSWER OWN QUESTION
  // =========================================================

  Future<void> createAnswer({
    required String questionId,
    required String content,
  }) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    final String cleanedContent =
    content.trim();

    if (cleanedContent.isEmpty) {
      throw Exception(
        'Please enter your answer.',
      );
    }

    // =====================================================
    // GET QUESTION
    // =====================================================

    final question =
    await supabase
        .from(
      'travel_questions',
    )
        .select(
      '''
              id,
              user_id,
              status,
              is_deleted
              ''',
    )
        .eq(
      'id',
      questionId,
    )
        .single();

    // =====================================================
    // QUESTION DELETED
    // =====================================================

    if (question['is_deleted'] ==
        true) {
      throw Exception(
        'This question is no longer available.',
      );
    }

    // =====================================================
    // OWNER CANNOT ANSWER OWN QUESTION
    // =====================================================

    if (question['user_id']
        .toString() ==
        user.id) {
      throw Exception(
        'You cannot answer your own question.',
      );
    }

    // =====================================================
    // RESOLVED QUESTION CANNOT RECEIVE NEW ANSWERS
    // =====================================================

    if (question['status']
        .toString() ==
        'resolved') {
      throw Exception(
        'This question has already been resolved.',
      );
    }

    // =====================================================
    // INSERT ANSWER
    // =====================================================

    await supabase
        .from(
      'travel_answers',
    )
        .insert({
      'question_id':
      questionId,

      'user_id':
      user.id,

      'content':
      cleanedContent,
    });
  }

  // =========================================================
  // UPDATE HUMAN ANSWER
  // =========================================================

  Future<void> updateAnswer({
    required String answerId,
    required String content,
  }) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    final String cleanedContent =
    content.trim();

    if (cleanedContent.isEmpty) {
      throw Exception(
        'Answer cannot be empty.',
      );
    }

    await supabase
        .from(
      'travel_answers',
    )
        .update({
      'content':
      cleanedContent,

      'updated_at':
      DateTime.now()
          .toUtc()
          .toIso8601String(),
    })
        .eq(
      'id',
      answerId,
    )
        .eq(
      'user_id',
      user.id,
    );
  }

  // =========================================================
  // DELETE HUMAN ANSWER
  // =========================================================

  Future<void> deleteAnswer(
      String answerId,
      ) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    await supabase
        .from(
      'travel_answers',
    )
        .delete()
        .eq(
      'id',
      answerId,
    )
        .eq(
      'user_id',
      user.id,
    );
  }

  // =========================================================
  // HELPFUL / LIKE ANSWER
  // =========================================================

  Future<void> toggleHelpful(
      String answerId,
      ) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    final existing =
    await supabase
        .from(
      'travel_answer_likes',
    )
        .select(
      'id',
    )
        .eq(
      'answer_id',
      answerId,
    )
        .eq(
      'user_id',
      user.id,
    )
        .maybeSingle();

    // =====================================================
    // ADD HELPFUL
    // =====================================================

    if (existing == null) {
      await supabase
          .from(
        'travel_answer_likes',
      )
          .insert({
        'answer_id':
        answerId,

        'user_id':
        user.id,
      });

      return;
    }

    // =====================================================
    // REMOVE HELPFUL
    // =====================================================

    await supabase
        .from(
      'travel_answer_likes',
    )
        .delete()
        .eq(
      'id',
      existing['id'],
    );
  }
}