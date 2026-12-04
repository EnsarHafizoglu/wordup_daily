// lib/data/repositories/word_repository.dart
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_word_progress.dart';

class WordRepository {
  final SupabaseClient _client;

  WordRepository(this._client);

  /// Resolves bundled/local catalog IDs (for example `a1_hello`) to the
  /// Supabase UUID used by progress tables. Local fallback words must never be
  /// written to UUID foreign keys using their bundled IDs.
  Future<String?> resolveCatalogWordId({
    required String wordId,
    String? catalogKey,
    required String word,
  }) async {
    final uuidPattern = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
    );
    if (uuidPattern.hasMatch(wordId)) {
      final byId = await _client
          .from('words')
          .select('id')
          .eq('id', wordId)
          .maybeSingle();
      if (byId != null) return byId['id'] as String;
    }

    if (catalogKey != null && catalogKey.isNotEmpty) {
      try {
        final byCatalogKey = await _client
            .from('words')
            .select('id')
            .eq('catalog_key', catalogKey)
            .limit(1)
            .maybeSingle();
        if (byCatalogKey != null) return byCatalogKey['id'] as String;
      } on PostgrestException {
        // Bazı veritabanlarında catalog_key sütunu yok; kelimeyle eşleştir.
      }
    }

    // ilike joker karakterlerini (% ve _) düz metin olarak ara.
    final pattern = word
        .trim()
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    final byWord = await _client
        .from('words')
        .select('id')
        .ilike('word', pattern)
        .limit(1)
        .maybeSingle();
    return byWord?['id'] as String?;
  }

  Future<Map<String, Map<String, dynamic>>> fetchProgressMap(
      String userId) async {
    final rows = await _client
        .from('user_word_progress')
        .select(
            'word_id,status,correct_count,incorrect_count,last_reviewed_at,next_review_at,interval_days,ease_factor,review_streak,created_at,words(id,word)')
        .eq('user_id', userId);
    return {
      for (final row in rows as List)
        (row as Map<String, dynamic>)['word_id'] as String:
            Map<String, dynamic>.from(row),
    };
  }

  // Tekrar zamanı gelmiş kelimeleri getir (kullanıcı bazlı)
  Future<List<Map<String, dynamic>>> fetchDueWords(String userId,
      {int limit = 20}) async {
    final now = DateTime.now().toUtc().toIso8601String();

    final data = await _client
        .from('user_word_progress')
        .select('*, words(*)')
        .eq('user_id', userId)
        .lte('next_review_at', now)
        .order('next_review_at')
        .limit(limit);

    return List<Map<String, dynamic>>.from(data as List);
  }

  // Kelime ilerleme durumunu kaydet (SM-2 sonrası)
  Future<UserWordProgress> upsertProgress({
    required String userId,
    required String wordId,
    required String status,
    required int correctCount,
    required int incorrectCount,
    required DateTime nextReviewAt,
    required int intervalDays,
    required double easeFactor,
    int reviewStreak = 0,
  }) async {
    final data = await _client
        .from('user_word_progress')
        .upsert(
          {
            'user_id': userId,
            'word_id': wordId,
            'status': status,
            'correct_count': correctCount,
            'incorrect_count': incorrectCount,
            'last_reviewed_at': DateTime.now().toUtc().toIso8601String(),
            'next_review_at': nextReviewAt.toIso8601String(),
            'interval_days': intervalDays,
            'ease_factor': easeFactor,
            'review_streak': reviewStreak,
          },
          onConflict: 'user_id,word_id',
        )
        .select()
        .single();

    return UserWordProgress.fromJson(data);
  }

  Future<UserWordProgress?> fetchProgress({
    required String userId,
    required String wordId,
  }) async {
    final data = await _client
        .from('user_word_progress')
        .select()
        .eq('user_id', userId)
        .eq('word_id', wordId)
        .maybeSingle();
    return data == null ? null : UserWordProgress.fromJson(data);
  }

  Future<void> recordStudyActivity({
    required String userId,
    required String wordId,
    required bool correct,
    required bool isNew,
    required int dailyGoal,
  }) async {
    try {
      await _client.rpc('record_daily_activity', params: {
        'p_word_id': wordId,
        'p_correct': correct,
        'p_is_new': isNew,
        'p_daily_goal': dailyGoal,
      });
    } on PostgrestException catch (error) {
      // Keep activity syncing with projects that have not applied the new
      // goal-tracking migration yet. Local events remain authoritative there.
      if (error.code != 'PGRST202' && error.code != '42883') rethrow;
      await _client.rpc('record_daily_activity', params: {
        'p_correct': correct,
      });
    }
  }

  Future<Set<String>> fetchGoalCompletedStudyDateKeys(String userId) async {
    final rows = await _client
        .from('daily_activity')
        .select('activity_date,studied_count,daily_goal')
        .eq('user_id', userId);
    return (rows as List)
        .where((row) {
          final activity = row as Map<String, dynamic>;
          final studiedCount =
              (activity['studied_count'] as num?)?.toInt() ?? 0;
          final dailyGoal = (activity['daily_goal'] as num?)?.toInt() ?? 10;
          return studiedCount >= dailyGoal;
        })
        .map((row) => (row as Map<String, dynamic>)['activity_date'] as String)
        .toSet();
  }

  Future<int> fetchTodayNewWordCount(String userId) async {
    final now = DateTime.now();
    final today = '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    final rows = await _client
        .from('daily_word_activity')
        .select('word_id')
        .eq('user_id', userId)
        .eq('activity_date', today)
        .eq('is_new', true);
    return (rows as List).length;
  }

  Future<int> fetchTodayStudyWordCount(String userId) async {
    return (await fetchTodayStudyWordIds(userId)).length;
  }

  Future<Set<String>> fetchTodayStudyWordIds(String userId) async {
    final now = DateTime.now();
    final today = '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    final rows = await _client
        .from('daily_word_activity')
        .select('word_id')
        .eq('user_id', userId)
        .eq('activity_date', today);
    return (rows as List)
        .map((row) => (row as Map<String, dynamic>)['word_id'] as String)
        .toSet();
  }

  // Kullanıcı istatistikleri
  Future<Map<String, int>> fetchUserStats(
    String userId, {
    Map<String, Map<String, dynamic>> localProgress = const {},
  }) async {
    final data = await _client
        .from('user_word_progress')
        .select('word_id, status, last_reviewed_at')
        .eq('user_id', userId);

    final byWord = <String, Map<String, dynamic>>{
      for (final row in data as List)
        (row as Map<String, dynamic>)['word_id'] as String: row,
    };
    for (final entry in localProgress.entries) {
      final remote = byWord[entry.key];
      final localDate = DateTime.tryParse(
        entry.value['last_reviewed_at'] as String? ?? '',
      );
      final remoteDate = DateTime.tryParse(
        remote?['last_reviewed_at'] as String? ?? '',
      );
      if (remote == null ||
          (localDate != null &&
              (remoteDate == null || localDate.isAfter(remoteDate)))) {
        byWord[entry.key] = entry.value;
      }
    }
    final list = byWord.values;
    return {
      'total': list.length,
      'new': list.where((e) => e['status'] == 'new').length,
      'learning': list.where((e) => e['status'] == 'learning').length,
      'review': list.where((e) => e['status'] == 'review').length,
      'mastered': list.where((e) => e['status'] == 'mastered').length,
    };
  }
}
