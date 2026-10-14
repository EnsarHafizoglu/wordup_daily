// lib/data/repositories/word_repository.dart
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/word.dart';
import '../models/user_word_progress.dart';

class WordRepository {
  final SupabaseClient _client;

  WordRepository(this._client);

  // Belirli bir seviyedeki aktif kelimeleri getir
  Future<List<Word>> fetchWordsByLevel(String level, {int limit = 50}) async {
    final data = await _client
        .from('words')
        .select()
        .eq('level', level)
        .eq('is_active', true)
        .order('created_at')
        .limit(limit);

    return (data as List).map((e) => Word.fromJson(e as Map<String, dynamic>)).toList();
  }

  // Tekrar zamanı gelmiş kelimeleri getir (kullanıcı bazlı)
  Future<List<Map<String, dynamic>>> fetchDueWords(String userId, {int limit = 20}) async {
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

  // Kullanıcının hiç görmediği yeni kelimelerden rastgele getir
  Future<List<Word>> fetchNewWords(
    String userId,
    String level, {
    int limit = 10,
  }) async {
    // Kullanıcının daha önce gördüğü kelime ID'leri
    final seenIds = await _client
        .from('user_word_progress')
        .select('word_id')
        .eq('user_id', userId);

    final seenWordIds = (seenIds as List)
        .map((e) => (e as Map<String, dynamic>)['word_id'] as String)
        .toList();

    var query = _client
        .from('words')
        .select()
        .eq('level', level)
        .eq('is_active', true);

    if (seenWordIds.isNotEmpty) {
      query = query.not('id', 'in', '(${seenWordIds.map((id) => "'$id'").join(',')})');
    }

    final data = await query.limit(limit);
    return (data as List).map((e) => Word.fromJson(e as Map<String, dynamic>)).toList();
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
  }) async {
    final data = await _client.from('user_word_progress').upsert(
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
      },
      onConflict: 'user_id,word_id',
    ).select().single();

    return UserWordProgress.fromJson(data as Map<String, dynamic>);
  }

  // Favori kelimeler
  Future<List<Word>> fetchFavorites(String userId) async {
    final data = await _client
        .from('favorites')
        .select('words(*)')
        .eq('user_id', userId);

    return (data as List)
        .map((e) => Word.fromJson((e as Map<String, dynamic>)['words'] as Map<String, dynamic>))
        .toList();
  }

  Future<void> addFavorite(String userId, String wordId) async {
    await _client.from('favorites').upsert({
      'user_id': userId,
      'word_id': wordId,
    });
  }

  Future<void> removeFavorite(String userId, String wordId) async {
    await _client
        .from('favorites')
        .delete()
        .eq('user_id', userId)
        .eq('word_id', wordId);
  }

  // Kullanıcı istatistikleri
  Future<Map<String, int>> fetchUserStats(String userId) async {
    final data = await _client
        .from('user_word_progress')
        .select('status')
        .eq('user_id', userId);

    final list = data as List;
    return {
      'total': list.length,
      'new': list.where((e) => e['status'] == 'new').length,
      'learning': list.where((e) => e['status'] == 'learning').length,
      'mastered': list.where((e) => e['status'] == 'mastered').length,
    };
  }
}
