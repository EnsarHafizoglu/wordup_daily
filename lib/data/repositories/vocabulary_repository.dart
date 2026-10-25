import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../database/database_helper.dart';
import '../../core/utils/cefr.dart';
import '../../core/utils/study_word_match.dart';
import '../catalog/word_extras.dart';
import '../models/learning_content_type.dart';
import '../models/vocabulary_word.dart';
import '../models/word_sense.dart';
import 'daily_review_repository.dart';
import 'word_repository.dart';

class VocabularyRepository {
  static Future<void>? _sharedInitialization;

  final DatabaseHelper _databaseHelper;
  final SupabaseClient? _client;
  final Map<String, Future<List<Map<String, dynamic>>>> _remoteWordRows = {};
  Future<List<Map<String, dynamic>>>? _remotePhraseRows;
  bool _localCatalogSynced = false;
  bool _localPhraseCatalogSynced = false;

  VocabularyRepository(this._databaseHelper, [this._client]);

  Future<void> initialize() => _sharedInitialization ??= _initializeCatalog();

  /// Drops cached Supabase pages so newly added words are included in the next
  /// learning session and widget catalog refresh.
  void refreshRemoteCatalog() {
    _remoteWordRows.clear();
    _remotePhraseRows = null;
    _localCatalogSynced = false;
    _localPhraseCatalogSynced = false;
  }

  Future<void> _initializeCatalog() async {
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
            'id': word['id'],
            'word': word['word'],
            'meaning_tr': word['meaning_tr'],
            'example_en': word['example_en'],
            'example_tr': word['example_tr'],
            'pronunciation': word['pronunciation'],
            'part_of_speech': word['part_of_speech'],
            'category_id': word['category_id'],
            'level': word['level'],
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
    String? maxLevel,
    LearningContentType? contentType,
    bool favoritesOnly = false,
    bool descending = false,
    bool unseenOnly = false,
    bool dueOnly = false,
  }) async {
    await initialize();
    final exposedIds =
        (unseenOnly || dueOnly) ? await getExposedWordIds() : <String>{};
    if (_client != null) {
      try {
        final rows = await _fetchRemoteWordRows(
          categoryId: categoryId,
          level: level,
          descending: descending,
        );
        if (!_localCatalogSynced) {
          final catalogRows = await _fetchRemoteWordRows(descending: false);
          final catalogWords =
              catalogRows.map((row) => _fromRemote(row, false)).toList();
          await _syncRemoteWordsToLocal(catalogWords);
          _localCatalogSynced = true;
        }

        // Fixed phrases live in public.phrases. Keep them separate from the
        // general words catalog, then adapt them to the shared study model.
        var phraseWords = <VocabularyWord>[];
        if ((contentType == null ||
                contentType == LearningContentType.collocation) &&
            (categoryId == null || categoryId == 'collocations')) {
          try {
            final phraseRows = await _fetchRemotePhraseRows();
            phraseWords = phraseRows
                .map(_fromRemotePhrase)
                .where((word) =>
                    (level == null || word.level == level) &&
                    (maxLevel == null ||
                        isLevelAtOrBelow(word.level, maxLevel)))
                .toList();
            if (!_localPhraseCatalogSynced) {
              await _writeRemoteWordsToLocal(phraseWords);
              _localPhraseCatalogSynced = true;
            }
          } catch (_) {
            // Phrase content is optional while offline or before its table is
            // available; the existing local catalog remains usable.
          }
        }

        final userId = _client.auth.currentUser?.id;
        final favoriteIds = <String>{};
        final progressRows = <Map<String, dynamic>>[];
        if (userId != null && (unseenOnly || dueOnly)) {
          final progressQuery = _client
              .from('user_word_progress')
              .select('word_id, status, next_review_at, last_reviewed_at')
              .eq('user_id', userId);
          progressRows.addAll(await progressQuery);
        }
        final localProgress = (unseenOnly || dueOnly)
            ? await getLocalProgress()
            : const <String, Map<String, dynamic>>{};
        final latestProgress = <String, Map<String, dynamic>>{
          for (final row in progressRows) row['word_id'] as String: row,
        };
        for (final entry in localProgress.entries) {
          final remote = latestProgress[entry.key];
          final localAt = DateTime.tryParse(
            entry.value['last_reviewed_at'] as String? ?? '',
          );
          final remoteAt = DateTime.tryParse(
            remote?['last_reviewed_at'] as String? ?? '',
          );
          if (remote == null ||
              (localAt != null &&
                  (remoteAt == null || localAt.isAfter(remoteAt)))) {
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
          favoriteIds.addAll(
            favorites.map((row) => row['word_id'] as String),
          );
        }
        final normalizedSearch = normalizeSearchText(search.trim());
        final phraseTexts = {
          for (final word in phraseWords) word.word.trim().toLowerCase(),
        };
        phraseWords = phraseWords
            .where((word) => _matchesFilters(
                  word,
                  search: normalizedSearch,
                  contentType: contentType,
                  maxLevel: maxLevel,
                  unseenOnly: unseenOnly,
                  dueOnly: dueOnly,
                  favoritesOnly: favoritesOnly,
                  seenIds: seenIds,
                  dueIds: dueIds,
                  localProgress: localProgress,
                  userId: userId,
                  now: now,
                ))
            .toList();
        final remoteWords = rows
            .map((row) => _withExtras(_fromRemote(
                  row,
                  favoriteIds.contains(row['id'] as String),
                )))
            .where((word) => _matchesFilters(
                  word,
                  search: normalizedSearch,
                  contentType: contentType,
                  maxLevel: maxLevel,
                  unseenOnly: unseenOnly,
                  dueOnly: dueOnly,
                  favoritesOnly: favoritesOnly,
                  seenIds: seenIds,
                  dueIds: dueIds,
                  localProgress: localProgress,
                  userId: userId,
                  now: now,
                ))
            .toList();
        final localOnly = await _queryLocalWords(
          search: search,
          categoryId: categoryId,
          level: level,
          maxLevel: maxLevel,
          contentType: contentType,
          favoritesOnly: favoritesOnly,
          descending: descending,
          unseenOnly: unseenOnly,
          dueOnly: dueOnly,
        );
        final remoteKeys = {
          ...phraseTexts,
          for (final word in remoteWords) word.word.trim().toLowerCase(),
        };
        return [
          ...phraseWords,
          ...remoteWords.where(
            (word) => !phraseTexts.contains(word.word.trim().toLowerCase()),
          ),
          ...localOnly.where(
            (word) => !remoteKeys.contains(word.word.trim().toLowerCase()),
          ),
        ];
      } catch (_) {
        // Keep the vocabulary usable offline or until Supabase is configured.
      }
    }
    return _queryLocalWords(
      search: search,
      categoryId: categoryId,
      level: level,
      maxLevel: maxLevel,
      contentType: contentType,
      favoritesOnly: favoritesOnly,
      descending: descending,
      unseenOnly: unseenOnly,
      dueOnly: dueOnly,
    );
  }

  Future<List<VocabularyWord>> _queryLocalWords({
    String search = '',
    String? categoryId,
    String? level,
    String? maxLevel,
    LearningContentType? contentType,
    bool favoritesOnly = false,
    bool descending = false,
    bool unseenOnly = false,
    bool dueOnly = false,
  }) async {
    final exposedIds =
        (unseenOnly || dueOnly) ? await getExposedWordIds() : <String>{};
    final database = await _databaseHelper.db;
    final where = <String>[];
    final whereArgs = <Object>[];
    final typeCategory = contentType?.categoryId;
    if (categoryId != null) {
      where.add('w.category_id = ?');
      whereArgs.add(categoryId);
    } else if (typeCategory != null) {
      if (contentType == LearningContentType.collocation) {
        where.add("w.category_id = 'collocations'");
      } else {
        where.add('w.category_id = ?');
        whereArgs.add(typeCategory);
      }
    } else if (contentType == LearningContentType.vocabulary) {
      where.add(
        "w.category_id NOT IN ('phrasal_verbs', 'idioms', 'collocations')",
      );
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
        .map((row) => _withExtras(VocabularyWord.fromMap(row)))
        .where((word) => _matchesFilters(
              word,
              search: normalizedSearch,
              contentType: contentType,
              maxLevel: maxLevel,
              unseenOnly: unseenOnly,
              dueOnly: dueOnly,
              favoritesOnly: favoritesOnly,
              seenIds: exposedIds,
              dueIds: const {},
              localProgress: progress,
              userId: null,
              now: now,
            ))
        .toList();
  }

  Future<void> _syncRemoteWordsToLocal(List<VocabularyWord> words) async {
    await _writeRemoteWordsToLocal(words);
  }

  Future<void> _writeRemoteWordsToLocal(List<VocabularyWord> words) async {
    final database = await _databaseHelper.db;
    await database.transaction((txn) async {
      final categoryRows =
          await txn.query('categories', columns: ['id', 'name']);
      final categoryIdByName = {
        for (final row in categoryRows)
          (row['name'] as String).trim().toLowerCase(): row['id'] as String,
      };
      final wordRows = await txn.query('words', columns: ['word']);
      final knownWords = wordRows
          .map((row) => (row['word'] as String).trim().toLowerCase())
          .toSet();

      for (final word in words) {
        final normalizedWord = word.word.trim().toLowerCase();
        if (knownWords.contains(normalizedWord)) continue;

        final normalizedCategory = word.categoryName.trim().toLowerCase();
        var categoryId = categoryIdByName[normalizedCategory];
        if (categoryId == null) {
          categoryId = 'remote_${word.categoryId}';
          await txn.insert(
            'categories',
            {
              'id': categoryId,
              'name': word.categoryName,
              'created_at': DateTime.now().toUtc().toIso8601String(),
            },
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
          categoryIdByName[normalizedCategory] = categoryId;
        }

        await txn.insert(
          'words',
          {
            'id': word.id,
            'word': word.word,
            'meaning_tr': word.meaningTr,
            'example_en': word.exampleEn,
            'example_tr': word.exampleTr,
            'pronunciation': word.pronunciation,
            'part_of_speech': word.partOfSpeech,
            'category_id': categoryId,
            'level': word.level,
            'is_favorite': 0,
            'created_at': word.createdAt.toUtc().toIso8601String(),
            'updated_at': word.updatedAt.toUtc().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        knownWords.add(normalizedWord);
      }
    });
  }

  Future<List<Map<String, dynamic>>> _fetchRemoteWordRows({
    String? categoryId,
    String? level,
    required bool descending,
  }) async {
    final key = '${categoryId ?? '*'}|${level ?? '*'}|$descending';
    final existing = _remoteWordRows[key];
    if (existing != null) return existing;

    final request = () async {
      final rows = <Map<String, dynamic>>[];
      const pageSize = 500;
      for (var offset = 0;; offset += pageSize) {
        var query = _client!.from('words').select('*, categories(name)');
        if (categoryId != null) query = query.eq('category_id', categoryId);
        if (level != null) query = query.eq('level', level);
        final page = await query
            .eq('is_active', true)
            .order('word', ascending: !descending)
            .range(offset, offset + pageSize - 1);
        rows.addAll((page as List).cast<Map<String, dynamic>>());
        if (page.length < pageSize) break;
      }
      return rows;
    }();
    _remoteWordRows[key] = request;
    try {
      return await request;
    } catch (_) {
      _remoteWordRows.remove(key);
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> _fetchRemotePhraseRows() {
    final existing = _remotePhraseRows;
    if (existing != null) return existing;
    final request = () async {
      final rows = <Map<String, dynamic>>[];
      const pageSize = 500;
      for (var offset = 0;; offset += pageSize) {
        final page = await _client!
            .from('phrases')
            .select('id, phrase_en, meaning_tr, category, level, is_active')
            .eq('is_active', true)
            .order('phrase_en')
            .range(offset, offset + pageSize - 1);
        rows.addAll((page as List).cast<Map<String, dynamic>>());
        if (page.length < pageSize) break;
      }
      return rows;
    }();
    _remotePhraseRows = request;
    return request.catchError((Object error) {
      _remotePhraseRows = null;
      throw error;
    });
  }

  Future<List<VocabularyWord>> getWordsForGroup(
    String group, {
    String search = '',
    LearningContentType? contentType,
    String? maxLevel,
  }) async {
    final dailyReview = DailyReviewRepository(_databaseHelper);
    await dailyReview.syncWidgetExposures();
    final words = await getWords(
      search: search,
      contentType: contentType,
      maxLevel: maxLevel,
    );
    final progress = await _getCurrentAccountProgress();
    final seenIds = await getExposedWordIds();
    final todayIds = group == 'daily'
        ? await _getTodayStudyWordIds(dailyReview)
        : const <String>{};
    final todayWordTexts = group == 'daily'
        ? (await dailyReview.getTodayStudyWords())
            .map((word) => word.word)
            .toSet()
        : const <String>{};
    final now = DateTime.now().toUtc();

    return words.where((word) {
      final row = progress[word.id];
      final status = row?['status'] as String? ?? 'new';
      final seen = seenIds.contains(word.id) || row != null;
      final dueAt =
          DateTime.tryParse(row?['next_review_at'] as String? ?? '')?.toUtc();
      final due = status != 'new' && (dueAt == null || !dueAt.isAfter(now));
      return switch (group) {
        'daily' => matchesTodayStudyWord(
            wordId: word.id,
            word: word.word,
            studiedWordIds: todayIds,
            studiedWordTexts: todayWordTexts,
          ),
        'review' => status == 'review' || due,
        'learned' || 'all' => status == 'learning' || status == 'mastered',
        'new' => !seen,
        _ => true,
      };
    }).toList();
  }

  Future<Map<String, int>> getWordGroupCounts({
    LearningContentType? contentType,
    String? maxLevel,
  }) async {
    await DailyReviewRepository(_databaseHelper).syncWidgetExposures();
    final words = await getWords(contentType: contentType, maxLevel: maxLevel);
    final progress = await _getCurrentAccountProgress();
    final seenIds = await getExposedWordIds();
    final dailyReview = DailyReviewRepository(_databaseHelper);
    final todayIds = await _getTodayStudyWordIds(dailyReview);
    final todayWordTexts = (await dailyReview.getTodayStudyWords())
        .map((word) => word.word)
        .toSet();
    final now = DateTime.now().toUtc();
    final counts = {'daily': 0, 'review': 0, 'learned': 0, 'new': 0};

    for (final word in words) {
      final row = progress[word.id];
      final status = row?['status'] as String? ?? 'new';
      final seen = seenIds.contains(word.id) || row != null;
      final dueAt =
          DateTime.tryParse(row?['next_review_at'] as String? ?? '')?.toUtc();
      final due = status != 'new' && (dueAt == null || !dueAt.isAfter(now));
      if (matchesTodayStudyWord(
        wordId: word.id,
        word: word.word,
        studiedWordIds: todayIds,
        studiedWordTexts: todayWordTexts,
      )) {
        counts['daily'] = counts['daily']! + 1;
      }
      if (status == 'review' || due) {
        counts['review'] = counts['review']! + 1;
      }
      if (status == 'learning' || status == 'mastered') {
        counts['learned'] = counts['learned']! + 1;
      }
      if (!seen) counts['new'] = counts['new']! + 1;
    }
    return counts;
  }

  Future<Set<String>> _getTodayStudyWordIds(
    DailyReviewRepository dailyReview,
  ) async {
    final ids = await dailyReview.getTodayStudyWordIds();
    final userId = _client?.auth.currentUser?.id;
    if (userId == null || _client == null) return ids;
    try {
      return {
        ...ids,
        ...await WordRepository(_client).fetchTodayStudyWordIds(userId),
      };
    } catch (_) {
      return ids;
    }
  }

  Future<Map<String, Map<String, dynamic>>> _getCurrentAccountProgress() async {
    final userId = _client?.auth.currentUser?.id;
    if (userId == null) return getLocalProgress();
    try {
      final rows = await _client!
          .from('user_word_progress')
          .select('word_id,status,last_reviewed_at,next_review_at')
          .eq('user_id', userId);
      final progress = {
        for (final row in rows as List)
          (row as Map<String, dynamic>)['word_id'] as String:
              Map<String, dynamic>.from(row),
      };
      final localProgress = await getLocalProgress();
      for (final entry in localProgress.entries) {
        final remote = progress[entry.key];
        final localAt = DateTime.tryParse(
          entry.value['last_reviewed_at'] as String? ?? '',
        );
        final remoteAt = DateTime.tryParse(
          remote?['last_reviewed_at'] as String? ?? '',
        );
        if (remote == null ||
            (localAt != null &&
                (remoteAt == null || localAt.isAfter(remoteAt)))) {
          progress[entry.key] = entry.value;
        }
      }
      return progress;
    } catch (_) {
      // Preserve offline access when the account's progress cannot be fetched.
      return getLocalProgress();
    }
  }

  Future<Set<String>> getExposedWordIds() async {
    return DailyReviewRepository(_databaseHelper).getSeenWordIds();
  }

  VocabularyWord _withExtras(VocabularyWord word) {
    final extra = wordExtrasById[word.catalogKey ?? word.id];
    if (extra == null) return word;
    return word.copyWith(
      synonyms: word.synonyms.isEmpty ? extra.synonyms : word.synonyms,
      senses: word.senses.isEmpty ? extra.senses : word.senses,
      grammarNote: word.grammarNote ?? extra.grammarNote,
      usageNote: word.usageNote ?? extra.usageNote,
    );
  }

  bool _matchesFilters(
    VocabularyWord word, {
    required String search,
    required LearningContentType? contentType,
    required String? maxLevel,
    required bool unseenOnly,
    required bool dueOnly,
    required bool favoritesOnly,
    required Set<String> seenIds,
    required Set<String> dueIds,
    required Map<String, Map<String, dynamic>> localProgress,
    required String? userId,
    required DateTime now,
  }) {
    if (contentType != null &&
        contentType != LearningContentType.dialogue &&
        word.contentType != contentType) {
      return false;
    }
    if (maxLevel != null && !isLevelAtOrBelow(word.level, maxLevel)) {
      return false;
    }
    if (unseenOnly &&
        (seenIds.contains(word.id) || localProgress.containsKey(word.id))) {
      return false;
    }
    if (dueOnly) {
      final isDue = userId == null
          ? _isDue(localProgress[word.id], now)
          : dueIds.contains(word.id);
      if (!isDue) return false;
    }
    if (favoritesOnly && !word.isFavorite) return false;
    if (search.isNotEmpty) {
      final haystack = normalizeSearchText(
        '${word.word} ${word.meaningTr} ${word.exampleEn} ${word.synonyms.join(' ')}',
      );
      if (!haystack.contains(search)) return false;
    }
    return true;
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
    final userId = _client?.auth.currentUser?.id;
    final rows = userId == null
        ? await database.query('local_word_progress')
        : await database.query(
            'account_word_progress',
            where: 'user_id = ?',
            whereArgs: [userId],
          );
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
    final userId = _client?.auth.currentUser?.id;
    await database.insert(
      userId == null ? 'local_word_progress' : 'account_word_progress',
      {
        if (userId != null) 'user_id': userId,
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

  Future<void> restoreAccountProgress({
    required String userId,
    required WordRepository wordRepository,
    required DailyReviewRepository dailyReviewRepository,
  }) async {
    await initialize();
    final remoteProgress = await wordRepository.fetchProgressMap(userId);
    if (remoteProgress.isEmpty) return;

    final localProgress = await getLocalProgress();
    final database = await _databaseHelper.db;
    if (_client != null) {
      try {
        await getWords();
      } catch (_) {
        // Remote catalog additions are optional; the bundled catalog remains usable.
      }
    }
    final wordRows = await database.query('words', columns: ['id', 'word']);
    final localWordIdByText = {
      for (final row in wordRows)
        (row['word'] as String).trim().toLowerCase(): row['id'] as String,
    };

    for (final entry in remoteProgress.entries) {
      final remote = entry.value;
      final remoteWord = remote['words'];
      final remoteWordText =
          remoteWord is Map ? remoteWord['word'] as String? : null;
      final wordId = localWordIdByText[remoteWordText?.trim().toLowerCase()] ??
          (localWordIdByText.values.contains(entry.key) ? entry.key : null);
      if (wordId == null) continue;
      await dailyReviewRepository.remapStudyEventWordId(
        oldWordId: entry.key,
        newWordId: wordId,
      );
      final local = localProgress[wordId];
      final remoteReviewedAt = DateTime.tryParse(
        remote['last_reviewed_at'] as String? ?? '',
      );
      final localReviewedAt = DateTime.tryParse(
        local?['last_reviewed_at'] as String? ?? '',
      );
      final remoteIsNewer = local == null ||
          (remoteReviewedAt != null &&
              (localReviewedAt == null ||
                  remoteReviewedAt.isAfter(localReviewedAt)));

      if (remoteIsNewer) {
        await saveLocalProgress(
          wordId: wordId,
          status: remote['status'] as String? ?? 'new',
          correctCount: (remote['correct_count'] as num?)?.toInt() ?? 0,
          incorrectCount: (remote['incorrect_count'] as num?)?.toInt() ?? 0,
          lastReviewedAt: remoteReviewedAt ?? DateTime.now().toUtc(),
          nextReviewAt: DateTime.tryParse(
                remote['next_review_at'] as String? ?? '',
              ) ??
              DateTime.now().toUtc(),
          intervalDays: (remote['interval_days'] as num?)?.toInt() ?? 0,
          easeFactor: (remote['ease_factor'] as num?)?.toDouble() ?? 2.5,
          reviewStreak: (remote['review_streak'] as num?)?.toInt() ?? 0,
        );
      }

      final latestReviewedAt = remoteIsNewer
          ? remoteReviewedAt
          : localReviewedAt ?? remoteReviewedAt;
      if (latestReviewedAt != null &&
          localWordIdByText.values.contains(wordId)) {
        await dailyReviewRepository.recordStudyEvent(
          wordId: wordId,
          isNew: false,
          at: latestReviewedAt.toLocal(),
        );
      }
    }
  }

  Future<VocabularyWord?> getWord(String id) async {
    if (_client != null) {
      try {
        Map<String, dynamic>? phrase;
        try {
          phrase = await _client
              .from('phrases')
              .select('id, phrase_en, meaning_tr, category, level, is_active')
              .eq('id', id)
              .eq('is_active', true)
              .maybeSingle();
        } catch (_) {
          // The phrase table can be unavailable while regular words are not.
        }
        if (phrase != null) return _fromRemotePhrase(phrase);
        var row = await _client
            .from('words')
            .select('*, categories(name)')
            .eq('catalog_key', id)
            .maybeSingle();
        row ??= await _client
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
          return _withExtras(_fromRemote(row, isFavorite));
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
    return rows.isEmpty
        ? null
        : _withExtras(VocabularyWord.fromMap(rows.first));
  }

  Future<void> setFavorite(String id, bool isFavorite) async {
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
    final userId = _client?.auth.currentUser?.id;
    if (_client == null || userId == null) return;
    try {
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
    } catch (_) {
      // Local-only catalog items are not in the remote words table yet.
    }
  }

  Future<void> markRemembered(String wordId) async {
    final previous = (await getLocalProgress())[wordId];
    final now = DateTime.now().toUtc();
    await saveLocalProgress(
      wordId: wordId,
      status: 'learning',
      correctCount: ((previous?['correct_count'] as int?) ?? 0) + 1,
      incorrectCount: (previous?['incorrect_count'] as int?) ?? 0,
      lastReviewedAt: now,
      nextReviewAt: now.add(const Duration(days: 1)),
      intervalDays: 1,
      easeFactor: (previous?['ease_factor'] as num?)?.toDouble() ?? 2.5,
      reviewStreak: ((previous?['review_streak'] as int?) ?? 0) + 1,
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
    final rawSenses = row['senses'];
    return VocabularyWord(
      id: row['id'] as String,
      catalogKey: row['catalog_key'] as String?,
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
      synonyms: ((row['synonyms'] as List?) ?? const [])
          .map((item) => item.toString())
          .toList(),
      senses: ((rawSenses as List?) ?? const [])
          .whereType<Map>()
          .map((sense) => WordSense.fromMap(
                sense.map((key, value) => MapEntry(key.toString(), value)),
              ))
          .toList(),
      grammarNote: row['grammar_note'] as String?,
      usageNote: row['usage_note'] as String?,
    );
  }

  VocabularyWord _fromRemotePhrase(Map<String, dynamic> row) {
    final now = DateTime.now().toUtc();
    return VocabularyWord(
      id: row['id'].toString(),
      word: row['phrase_en'] as String,
      meaningTr: row['meaning_tr'] as String,
      exampleEn: '',
      exampleTr: '',
      pronunciation: null,
      partOfSpeech: 'kalıplaşmış cümle',
      categoryId: 'collocations',
      categoryName: 'Kelime Grupları',
      level: row['level'] as String? ?? 'A1',
      isFavorite: false,
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ?? now,
      contentType: LearningContentType.collocation,
      usageNote: row['category'] as String?,
    );
  }
}
