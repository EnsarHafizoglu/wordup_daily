import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../database/database_helper.dart';
import 'daily_review_repository.dart';
import '../models/vocabulary_word.dart';

class VocabularyRepository {
  final DatabaseHelper _databaseHelper;
  final SupabaseClient? _client;

  VocabularyRepository(this._databaseHelper, [this._client]);

  Future<void> initialize() async {
    final database = await _databaseHelper.db;
    final seed = jsonDecode(
      await rootBundle.loadString('assets/initial_words.json'),
    ) as Map<String, dynamic>;
    final categories = seed['categories'] as List<dynamic>;
    final words = seed['words'] as List<dynamic>;
    final now = DateTime.now().toUtc().toIso8601String();

    await database.transaction((txn) async {
      for (final item in categories) {
        final category = item as Map<String, dynamic>;
        await txn.insert(
          'categories',
          {'id': category['id'], 'name': category['name'], 'created_at': now},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      for (final item in words) {
        final word = item as Map<String, dynamic>;
        await txn.insert(
          'words',
          {
            ...word,
            'is_favorite': 0,
            'created_at': now,
            'updated_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
  }

  Future<List<WordCategory>> getCategories() async {
    if (_client != null) {
      try {
        final rows =
            await _client.from('categories').select('id, name').order('name');
        return (rows as List)
            .map((row) => WordCategory.fromMap(row as Map<String, dynamic>))
            .toList();
      } catch (_) {
        // Use the local catalog when offline or before the migration is applied.
      }
    }
    final database = await _databaseHelper.db;
    final rows =
        await database.query('categories', orderBy: 'name COLLATE NOCASE');
    return rows.map(WordCategory.fromMap).toList();
  }

  Future<List<VocabularyWord>> getWords({
    String search = '',
    String? categoryId,
    String? level,
    bool favoritesOnly = false,
    bool descending = false,
    bool unseenOnly = false,
    bool dueOnly = false,
  }) async {
    final exposedIds =
        (unseenOnly || dueOnly) ? await getExposedWordIds() : <String>{};
    if (_client != null) {
      try {
        final rows = <Map<String, dynamic>>[];
        const pageSize = 500;
        for (var offset = 0;; offset += pageSize) {
          var query = _client.from('words').select('*, categories(name)');
          if (categoryId != null) query = query.eq('category_id', categoryId);
          if (level != null) query = query.eq('level', level);
          final page = await query
              .eq('is_active', true)
              .order('word', ascending: !descending)
              .range(offset, offset + pageSize - 1);
          rows.addAll((page as List).cast<Map<String, dynamic>>());
          if (page.length < pageSize) break;
        }

        final userId = _client.auth.currentUser?.id;
        final favoriteIds = <String>{};
        final progressRows = <Map<String, dynamic>>[];
        if (userId != null && (unseenOnly || dueOnly)) {
          final progressQuery = _client
              .from('user_word_progress')
              .select('word_id, status, next_review_at, last_reviewed_at')
              .eq('user_id', userId);
          progressRows
              .addAll((await progressQuery) as List<Map<String, dynamic>>);
        }
        final localProgress = (unseenOnly || dueOnly)
            ? await getLocalProgress()
            : const <String, Map<String, dynamic>>{};
        final latestProgress = <String, Map<String, dynamic>>{
          for (final row in progressRows) row['word_id'] as String: row,
        };
        for (final entry in localProgress.entries) {
          final remote = latestProgress[entry.key];
          final localReviewedAt = DateTime.tryParse(
              entry.value['last_reviewed_at'] as String? ?? '');
          final remoteReviewedAt =
              DateTime.tryParse(remote?['last_reviewed_at'] as String? ?? '');
          if (remote == null ||
              (localReviewedAt != null &&
                  (remoteReviewedAt == null ||
                      localReviewedAt.isAfter(remoteReviewedAt)))) {
            latestProgress[entry.key] = entry.value;
          }
        }
        final seenIds = {...latestProgress.keys, ...exposedIds};
        final now = DateTime.now().toUtc();
        final dueIds = latestProgress.entries
            .where((entry) {
              final status = entry.value['status'] as String? ?? 'new';
              final dueAt = DateTime.tryParse(
                entry.value['next_review_at'] as String? ?? '',
              )?.toUtc();
              return status != 'new' && (dueAt == null || !dueAt.isAfter(now));
            })
            .map((entry) => entry.key)
            .toSet();
        if (userId != null) {
          final favorites = await _client
              .from('favorites')
              .select('word_id')
              .eq('user_id', userId);
          favoriteIds.addAll((favorites as List).map(
              (row) => (row as Map<String, dynamic>)['word_id'] as String));
        }
        final normalizedSearch = normalizeSearchText(search.trim());
        final remoteWords = rows
            .map((row) => _fromRemote(
                  row as Map<String, dynamic>,
                  favoriteIds.contains(row['id'] as String),
                ))
            .where((word) =>
                (!unseenOnly ||
                    (userId == null
                        ? !localProgress.containsKey(word.id)
                        : !seenIds.contains(word.id))) &&
                (!dueOnly ||
                    (userId == null
                        ? _isDue(localProgress[word.id], now)
                        : dueIds.contains(word.id))) &&
                (!favoritesOnly || word.isFavorite) &&
                (normalizedSearch.isEmpty ||
                    normalizeSearchText('${word.word} ${word.meaningTr}')
                        .contains(normalizedSearch)))
            .toList();
        return remoteWords;
      } catch (_) {
        // Keep the vocabulary usable offline or until Supabase is configured.
      }
    }
    final database = await _databaseHelper.db;
    final where = <String>[];
    final whereArgs = <Object>[];
    if (categoryId != null) {
      where.add('w.category_id = ?');
      whereArgs.add(categoryId);
    }
    if (level != null) {
      where.add('w.level = ?');
      whereArgs.add(level);
    }
    if (favoritesOnly) where.add('w.is_favorite = 1');

    final rows = await database.rawQuery('''
      SELECT w.*, c.name AS category_name
      FROM words w
      JOIN categories c ON c.id = w.category_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY w.word COLLATE NOCASE ${descending ? 'DESC' : 'ASC'}
    ''', whereArgs);
    final progress = (unseenOnly || dueOnly)
        ? await getLocalProgress()
        : const <String, Map<String, dynamic>>{};
    final now = DateTime.now().toUtc();
    final normalizedSearch = normalizeSearchText(search.trim());
    return rows
        .map(VocabularyWord.fromMap)
        .where((word) =>
            (!unseenOnly ||
                (!progress.containsKey(word.id) &&
                    !exposedIds.contains(word.id))) &&
            (!dueOnly || _isDue(progress[word.id], now)) &&
            (normalizedSearch.isEmpty ||
                normalizeSearchText('${word.word} ${word.meaningTr}')
                    .contains(normalizedSearch)))
        .toList();
  }

  Future<List<VocabularyWord>> getWordsForGroup(
    String group, {
    String search = '',
  }) async {
    await DailyReviewRepository(_databaseHelper).syncWidgetExposures();
    final words = await getWords(search: search);
    final localProgress = await getLocalProgress();
    final progress = <String, Map<String, dynamic>>{
      for (final entry in localProgress.entries) entry.key: entry.value,
    };
    final userId = _client?.auth.currentUser?.id;
    if (userId != null) {
      try {
        final rows = await _client!
            .from('user_word_progress')
            .select('word_id,status,last_reviewed_at,next_review_at')
            .eq('user_id', userId);
        for (final row in rows as List) {
          final remote = Map<String, dynamic>.from(row as Map);
          final id = remote['word_id'] as String;
          final local = progress[id];
          final localAt = DateTime.tryParse(
            local?['last_reviewed_at'] as String? ?? '',
          );
          final remoteAt = DateTime.tryParse(
            remote['last_reviewed_at'] as String? ?? '',
          );
          if (local == null ||
              (remoteAt != null &&
                  (localAt == null || remoteAt.isAfter(localAt)))) {
            progress[id] = remote;
          }
        }
      } catch (_) {
        // Keep the saved device progress available when Supabase is offline.
      }
    }

    final database = await _databaseHelper.db;
    final seenIds = await getExposedWordIds();
    final today = DateTime.now();
    final date = '${today.year.toString().padLeft(4, '0')}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    final todayRows = await database.query(
      'daily_word_exposures',
      columns: ['word_id'],
      where: 'exposure_date = ?',
      whereArgs: [date],
    );
    final todayIds = todayRows.map((row) => row['word_id'] as String).toSet();
    final now = DateTime.now().toUtc();

    return words.where((word) {
      final row = progress[word.id];
      final status = row?['status'] as String? ?? 'new';
      final seen = seenIds.contains(word.id) || row != null;
      final dueAt =
          DateTime.tryParse(row?['next_review_at'] as String? ?? '')?.toUtc();
      final due = status != 'new' && (dueAt == null || !dueAt.isAfter(now));
      return switch (group) {
        'daily' => todayIds.contains(word.id),
        'review' => status == 'review' || due || (seen && status == 'new'),
        'learned' => (status == 'learning' || status == 'mastered') && !due,
        'new' => !seen,
        _ => true,
      };
    }).toList();
  }

  Future<Map<String, int>> getWordGroupCounts() async {
    await DailyReviewRepository(_databaseHelper).syncWidgetExposures();
    final words = await getWords();
    final progress = await getLocalProgress();
    final userId = _client?.auth.currentUser?.id;
    if (userId != null) {
      try {
        final rows = await _client!
            .from('user_word_progress')
            .select('word_id,status,last_reviewed_at,next_review_at')
            .eq('user_id', userId);
        for (final row in rows as List) {
          final remote = Map<String, dynamic>.from(row as Map);
          final id = remote['word_id'] as String;
          final localAt = DateTime.tryParse(
            progress[id]?['last_reviewed_at'] as String? ?? '',
          );
          final remoteAt = DateTime.tryParse(
            remote['last_reviewed_at'] as String? ?? '',
          );
          if (!progress.containsKey(id) ||
              (remoteAt != null &&
                  (localAt == null || remoteAt.isAfter(localAt)))) {
            progress[id] = remote;
          }
        }
      } catch (_) {
        // Device progress remains available when Supabase is offline.
      }
    }

    final database = await _databaseHelper.db;
    final seenIds = await getExposedWordIds();
    final today = DateTime.now();
    final todayKey = '${today.year.toString().padLeft(4, '0')}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    final todayRows = await database.query(
      'daily_word_exposures',
      columns: ['word_id'],
      where: 'exposure_date = ?',
      whereArgs: [todayKey],
    );
    final todayIds = todayRows.map((row) => row['word_id'] as String).toSet();
    final now = DateTime.now().toUtc();
    final counts = {'daily': 0, 'review': 0, 'learned': 0, 'new': 0};

    for (final word in words) {
      final row = progress[word.id];
      final status = row?['status'] as String? ?? 'new';
      final seen = seenIds.contains(word.id) || row != null;
      final dueAt =
          DateTime.tryParse(row?['next_review_at'] as String? ?? '')?.toUtc();
      final due = status != 'new' && (dueAt == null || !dueAt.isAfter(now));
      if (todayIds.contains(word.id)) counts['daily'] = counts['daily']! + 1;
      if (status == 'review' || due || (seen && status == 'new')) {
        counts['review'] = counts['review']! + 1;
      }
      if ((status == 'learning' || status == 'mastered') && !due) {
        counts['learned'] = counts['learned']! + 1;
      }
      if (!seen) counts['new'] = counts['new']! + 1;
    }
    return counts;
  }

  Future<Set<String>> getExposedWordIds() async {
    final database = await _databaseHelper.db;
    final rows = await database.rawQuery(
      'SELECT DISTINCT word_id FROM daily_word_exposures',
    );
    return rows.map((row) => row['word_id'] as String).toSet();
  }

  bool _isDue(Map<String, dynamic>? progress, DateTime now) {
    if (progress == null || (progress['status'] as String? ?? 'new') == 'new') {
      return false;
    }
    final dueAt = DateTime.tryParse(
      progress['next_review_at'] as String? ?? '',
    )?.toUtc();
    return dueAt == null || !dueAt.isAfter(now);
  }

  Future<Map<String, Map<String, dynamic>>> getLocalProgress() async {
    final database = await _databaseHelper.db;
    final rows = await database.query('local_word_progress');
    return {for (final row in rows) row['word_id'] as String: row};
  }

  Future<void> saveLocalProgress({
    required String wordId,
    required String status,
    required int correctCount,
    required int incorrectCount,
    required DateTime lastReviewedAt,
    required DateTime nextReviewAt,
    required int intervalDays,
    required double easeFactor,
    int reviewStreak = 0,
  }) async {
    final database = await _databaseHelper.db;
    await database.insert(
      'local_word_progress',
      {
        'word_id': wordId,
        'status': status,
        'correct_count': correctCount,
        'incorrect_count': incorrectCount,
        'last_reviewed_at': lastReviewedAt.toUtc().toIso8601String(),
        'next_review_at': nextReviewAt.toUtc().toIso8601String(),
        'interval_days': intervalDays,
        'ease_factor': easeFactor,
        'review_streak': reviewStreak,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<VocabularyWord?> getWord(String id) async {
    if (_client != null) {
      try {
        final row = await _client
            .from('words')
            .select('*, categories(name)')
            .eq('id', id)
            .maybeSingle();
        if (row != null) {
          final userId = _client.auth.currentUser?.id;
          var isFavorite = false;
          if (userId != null) {
            final favorite = await _client
                .from('favorites')
                .select('word_id')
                .eq('user_id', userId)
                .eq('word_id', id)
                .maybeSingle();
            isFavorite = favorite != null;
          }
          return _fromRemote(row, isFavorite);
        }
      } catch (_) {
        // Fall back to the local catalog below.
      }
    }
    final database = await _databaseHelper.db;
    final rows = await database.rawQuery('''
      SELECT w.*, c.name AS category_name
      FROM words w
      JOIN categories c ON c.id = w.category_id
      WHERE w.id = ?
      LIMIT 1
    ''', [id]);
    return rows.isEmpty ? null : VocabularyWord.fromMap(rows.first);
  }

  Future<void> setFavorite(String id, bool isFavorite) async {
    final userId = _client?.auth.currentUser?.id;
    if (_client != null && userId != null) {
      if (isFavorite) {
        await _client.from('favorites').upsert(
          {'user_id': userId, 'word_id': id},
          onConflict: 'user_id,word_id',
        );
      } else {
        await _client
            .from('favorites')
            .delete()
            .eq('user_id', userId)
            .eq('word_id', id);
      }
      return;
    }
    final database = await _databaseHelper.db;
    await database.update(
      'words',
      {
        'is_favorite': isFavorite ? 1 : 0,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateCategory(String wordId, String categoryId) async {
    final database = await _databaseHelper.db;
    await database.update(
      'words',
      {
        'category_id': categoryId,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [wordId],
    );
  }

  static String normalizeSearchText(String value) =>
      value.toLowerCase().replaceAll('\u0307', '').replaceAll('ı', 'i');

  VocabularyWord _fromRemote(Map<String, dynamic> row, bool isFavorite) {
    final category = row['categories'];
    final categoryName = category is Map<String, dynamic>
        ? category['name'] as String? ?? 'Diğer'
        : 'Diğer';
    final now = DateTime.now().toUtc();
    return VocabularyWord(
      id: row['id'] as String,
      word: row['word'] as String,
      meaningTr: row['meaning_tr'] as String,
      exampleEn: row['example_en'] as String,
      exampleTr: row['example_tr'] as String,
      pronunciation: row['pronunciation'] as String?,
      partOfSpeech: row['part_of_speech'] as String? ?? 'kelime',
      categoryId: row['category_id'] as String? ?? 'other',
      categoryName: categoryName,
      level: row['level'] as String,
      isFavorite: isFavorite,
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ?? now,
    );
  }
}
