import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../database/database_helper.dart';
import '../../core/utils/cefr.dart';
import '../../core/utils/dialogue_word_lookup.dart';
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
  static final Map<String, int> _seedOrderByCatalogKey = {};
  static final Map<String, int> _seedOrderByWord = {};
  bool _localCatalogSynced = false;
  Future<void>? _remoteCatalogSync;

  VocabularyRepository(this._databaseHelper, [this._client]);

  Future<void> initialize() => _sharedInitialization ??= _initializeCatalog();

  Future<void> _initializeCatalog() async {
    final database = await _databaseHelper.db;
    final seed = jsonDecode(
      await rootBundle.loadString('assets/initial_words.json'),
    ) as Map<String, dynamic>;
    final categories = seed['categories'] as List<dynamic>;
    final words = seed['words'] as List<dynamic>;
    _seedOrderByCatalogKey.clear();
    _seedOrderByWord.clear();
    for (var i = 0; i < words.length; i++) {
      final word = words[i] as Map<String, dynamic>;
      _seedOrderByCatalogKey[word['id'] as String] = i;
      _seedOrderByWord[normalizeSearchText(word['word'] as String)] = i;
    }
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
      for (var i = 0; i < words.length; i++) {
        final item = words[i];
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
            'sort_order': i,
            'created_at': now,
            'updated_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        // Keep already cached rows in the same pedagogical order as the
        // bundled catalog until the Supabase order has been refreshed.
        await txn.update(
          'words',
          {'sort_order': i},
          where: 'word = ? COLLATE NOCASE',
          whereArgs: [word['word']],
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
            .where(
                (row) => (row as Map<String, dynamic>)['id'] != 'collocations')
            .map((row) => WordCategory.fromMap(row as Map<String, dynamic>))
            .toList();
      } catch (_) {
        // Use the local catalog when offline or before the migration is applied.
      }
    }
    final database = await _databaseHelper.db;
    final rows =
        await database.query('categories', orderBy: 'name COLLATE NOCASE');
    return rows
        .where((row) => row['id'] != 'collocations')
        .map(WordCategory.fromMap)
        .toList();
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
    Set<String>? allowedWordIds,
  }) async {
    if (allowedWordIds != null && allowedWordIds.isEmpty) return const [];
    if (contentType == LearningContentType.collocation ||
        categoryId == 'collocations') {
      return const [];
    }
    final initialization = initialize();
    final exposedIdsRequest = (unseenOnly || dueOnly)
        ? getExposedWordIds()
        : Future.value(<String>{});
    final remoteRowsRequest = _client == null
        ? null
        : _fetchRemoteWordRows(
            categoryId: categoryId,
            level: level,
            descending: descending,
          );
    await initialization;
    final exposedIds = await exposedIdsRequest;
    if (_client != null) {
      try {
        final rows = await remoteRowsRequest!;
        // The visible list only needs the filtered page. Syncing every remote
        // word into SQLite here added another full catalog download and a bulk
        // transaction before the first list could render.
        if (!_localCatalogSynced) _scheduleRemoteCatalogSync();

        final userId = _client.auth.currentUser?.id;
        final favoriteIds = <String>{};
        final progressRows = <Map<String, dynamic>>[];
        if (userId != null && (unseenOnly || dueOnly)) {
          progressRows.addAll(await _remoteProgressRows(userId));
        }
        final localProgress = (unseenOnly || dueOnly)
            ? await getLocalProgress()
            : <String, Map<String, dynamic>>{};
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
        if (unseenOnly || dueOnly) {
          await _aliasLocalCatalogProgress(
            rows,
            localProgress: localProgress,
            latestProgress: latestProgress,
            exposedIds: exposedIds,
          );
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
          favoriteIds.addAll(await _remoteFavoriteIds(userId));
        }
        final normalizedSearch = normalizeSearchText(search.trim());
        final remoteWords = rows
            .where((row) =>
                allowedWordIds == null ||
                allowedWordIds.contains(row['id'].toString()))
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
          allowedWordIds: allowedWordIds,
        );
        final remoteKeys =
            remoteWords.map((word) => word.word.trim().toLowerCase()).toSet();
        return [
          ...remoteWords,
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
      allowedWordIds: allowedWordIds,
    );
  }

  // Aynı ekranda art arda yapılan getWords çağrıları (yeni + tekrar + tümü)
  // ilerleme ve favori listesini tek istekte paylaşır. Kısa ömürlüdür;
  // cihazdaki daha yeni ilerleme zaten uzak kaydın üzerine yazılır.
  static const _remoteCacheTtl = Duration(seconds: 20);
  static _TimedRequest<List<Map<String, dynamic>>>? _progressRequest;
  static _TimedRequest<Set<String>>? _favoritesRequest;

  Future<List<Map<String, dynamic>>> _remoteProgressRows(String userId) {
    final cached = _progressRequest;
    if (cached != null && cached.isFreshFor(userId, _remoteCacheTtl)) {
      return cached.future;
    }
    final request = _TimedRequest(
      userId,
      () async {
        final rows = await _client!
            .from('user_word_progress')
            .select('word_id, status, next_review_at, last_reviewed_at')
            .eq('user_id', userId);
        return (rows as List).cast<Map<String, dynamic>>();
      }(),
    );
    _progressRequest = request;
    request.future.catchError((_) {
      if (identical(_progressRequest, request)) _progressRequest = null;
      return const <Map<String, dynamic>>[];
    });
    return request.future;
  }

  Future<Set<String>> _remoteFavoriteIds(String userId) {
    final cached = _favoritesRequest;
    if (cached != null && cached.isFreshFor(userId, _remoteCacheTtl)) {
      return cached.future;
    }
    final request = _TimedRequest(
      userId,
      () async {
        final rows = await _client!
            .from('favorites')
            .select('word_id')
            .eq('user_id', userId);
        return {for (final row in rows) row['word_id'] as String};
      }(),
    );
    _favoritesRequest = request;
    request.future.catchError((_) {
      if (identical(_favoritesRequest, request)) _favoritesRequest = null;
      return const <String>{};
    });
    return request.future;
  }

  /// Aynı kelime hem uygulamayla gelen yerel katalogda (ör. `a1_teacher`)
  /// hem de Supabase'de (uuid) bulunabilir. Yerel kimlikle tutulan ilerlemeyi
  /// sunucudaki kopyaya da uygula ki çalışılmış kelime yeniden "yeni" görünmesin.
  Future<void> _aliasLocalCatalogProgress(
    List<Map<String, dynamic>> remoteRows, {
    required Map<String, Map<String, dynamic>> localProgress,
    required Map<String, Map<String, dynamic>> latestProgress,
    required Set<String> exposedIds,
  }) async {
    final database = await _databaseHelper.db;
    final localRows = await database.query('words', columns: ['id', 'word']);
    final localIdByWord = <String, String>{
      for (final row in localRows)
        normalizeSearchText((row['word'] as String).trim()):
            row['id'] as String,
    };
    for (final row in remoteRows) {
      final remoteId = row['id']?.toString();
      final text = row['word']?.toString();
      if (remoteId == null || text == null) continue;
      final localId = localIdByWord[normalizeSearchText(text.trim())];
      if (localId == null || localId == remoteId) continue;
      final local = localProgress[localId];
      if (local != null) localProgress.putIfAbsent(remoteId, () => local);
      final latest = latestProgress[localId];
      if (latest != null) latestProgress.putIfAbsent(remoteId, () => latest);
      if (exposedIds.contains(localId)) exposedIds.add(remoteId);
    }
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
    Set<String>? allowedWordIds,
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
      where.add('w.category_id = ?');
      whereArgs.add(typeCategory);
    } else if (contentType == LearningContentType.vocabulary) {
      where.add(
        "w.category_id NOT IN ('phrasal_verbs', 'idioms', 'collocations')",
      );
    } else {
      where.add("w.category_id != 'collocations'");
    }
    if (level != null) {
      where.add('w.level = ?');
      whereArgs.add(level);
    }
    if (allowedWordIds != null) {
      if (allowedWordIds.isEmpty) return const [];
      where.add(
        'w.id IN (${List.filled(allowedWordIds.length, '?').join(', ')})',
      );
      whereArgs.addAll(allowedWordIds);
    }
    if (favoritesOnly) where.add('w.is_favorite = 1');

    final rows = await database.rawQuery('''
      SELECT w.*, c.name AS category_name
      FROM words w
      JOIN categories c ON c.id = w.category_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY w.sort_order ASC, w.word COLLATE NOCASE ASC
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

  void _scheduleRemoteCatalogSync() {
    if (_localCatalogSynced || _remoteCatalogSync != null) return;
    final sync = Future<void>.delayed(const Duration(seconds: 2))
        .then((_) => _syncRemoteCatalog());
    _remoteCatalogSync = sync;
    unawaited(sync.whenComplete(() {
      if (identical(_remoteCatalogSync, sync)) _remoteCatalogSync = null;
    }));
  }

  Future<void> _syncRemoteCatalog() async {
    try {
      final rows = await _fetchRemoteWordRows(descending: false);
      final words = rows
          .map((row) => _fromRemote(row, false))
          .where((word) => word.categoryId != 'collocations')
          .toList();
      await _syncRemoteWordsToLocal(words);
      _localCatalogSynced = true;
    } catch (_) {
      // The list stays usable from the already fetched Supabase rows.
    }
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
      final wordRows = await txn.query('words', columns: ['id', 'word']);
      final localIdByWord = {
        for (final row in wordRows)
          normalizeSearchText((row['word'] as String).trim()):
              row['id'] as String,
      };

      for (var index = 0; index < words.length; index++) {
        final word = words[index];
        final normalizedWord = word.word.trim().toLowerCase();
        final localId = localIdByWord[normalizeSearchText(normalizedWord)];
        if (localId != null) {
          await txn.update(
            'words',
            {'sort_order': index},
            where: 'id = ?',
            whereArgs: [localId],
          );
          continue;
        }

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
            'sort_order': index,
            'created_at': word.createdAt.toUtc().toIso8601String(),
            'updated_at': word.updatedAt.toUtc().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        localIdByWord[normalizeSearchText(normalizedWord)] = word.id;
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
      var hasSupabaseSortOrder = true;
      for (var offset = 0;; offset += pageSize) {
        Future<List<Map<String, dynamic>>> fetchPage({
          required bool withSortOrder,
        }) async {
          var query = _client!.from('words').select('*, categories(name)');
          if (categoryId != null) query = query.eq('category_id', categoryId);
          if (level != null) query = query.eq('level', level);
          final activeQuery = query.eq('is_active', true);
          final response = withSortOrder
              ? await activeQuery
                  .order('sort_order', ascending: true)
                  .order('created_at', ascending: true)
                  .order('id', ascending: true)
                  .range(offset, offset + pageSize - 1)
              : await activeQuery
                  .order('created_at', ascending: true)
                  .order('id', ascending: true)
                  .range(offset, offset + pageSize - 1);
          return (response as List).cast<Map<String, dynamic>>();
        }

        List<Map<String, dynamic>> page;
        try {
          page = await fetchPage(withSortOrder: true);
        } on PostgrestException catch (error) {
          if (!error.message.toLowerCase().contains('sort_order')) rethrow;
          hasSupabaseSortOrder = false;
          page = await fetchPage(withSortOrder: false);
        }
        rows.addAll(page);
        if (page.length < pageSize) break;
      }
      if (!hasSupabaseSortOrder) {
        rows.sort(_compareRemoteRowsInFallbackOrder);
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

  int _compareRemoteRowsInFallbackOrder(
    Map<String, dynamic> first,
    Map<String, dynamic> second,
  ) {
    int? seedOrder(Map<String, dynamic> row) {
      final key = row['catalog_key']?.toString();
      if (key != null) {
        final byKey = _seedOrderByCatalogKey[key];
        if (byKey != null) return byKey;
      }
      final word = row['word']?.toString();
      return word == null ? null : _seedOrderByWord[normalizeSearchText(word)];
    }

    final firstOrder = seedOrder(first);
    final secondOrder = seedOrder(second);
    if (firstOrder != null && secondOrder != null) {
      return firstOrder.compareTo(secondOrder);
    }
    if (firstOrder != null) return -1;
    if (secondOrder != null) return 1;
    final createdOrder = (first['created_at']?.toString() ?? '')
        .compareTo(second['created_at']?.toString() ?? '');
    if (createdOrder != 0) return createdOrder;
    return (first['id']?.toString() ?? '')
        .compareTo(second['id']?.toString() ?? '');
  }

  Future<List<VocabularyWord>> getWordsForGroup(
    String group, {
    String search = '',
    LearningContentType? contentType,
    String? maxLevel,
    Set<String>? allowedWordIds,
    Set<String>? pathWordIds,
  }) async {
    final dailyReview = DailyReviewRepository(_databaseHelper);
    final wordRequest = getWords(
      search: search,
      contentType: contentType,
      maxLevel: maxLevel,
      allowedWordIds: allowedWordIds,
    );
    final results = await Future.wait<dynamic>([
      wordRequest,
      _getCurrentAccountProgress(),
      getExposedWordIds(),
      group == 'daily'
          ? _getTodayStudyWordIds(dailyReview)
          : Future.value(const <String>{}),
      group == 'daily'
          ? dailyReview.getTodayStudyWords()
          : Future.value(const <VocabularyWord>[]),
    ]);
    final words = results[0] as List<VocabularyWord>;
    final progress = results[1] as Map<String, Map<String, dynamic>>;
    final seenIds = results[2] as Set<String>;
    final todayIds = results[3] as Set<String>;
    final todayWordTexts =
        (results[4] as List<VocabularyWord>).map((word) => word.word).toSet();
    final now = DateTime.now().toUtc();

    return words.where((word) {
      final row = progress[word.id];
      final status = row?['status'] as String? ?? 'new';
      final seen = seenIds.contains(word.id) || row != null;
      final dueAt =
          DateTime.tryParse(row?['next_review_at'] as String? ?? '')?.toUtc();
      final due = status != 'new' && (dueAt == null || !dueAt.isAfter(now));
      if (!_inPathScope(group, word.id, pathWordIds)) return false;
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

  /// Today's words and reviews come only from the learner's own path stops
  /// when [pathWordIds] is given, so words of other levels never mix in.
  static bool _inPathScope(
    String group,
    String wordId,
    Set<String>? pathWordIds,
  ) {
    if (pathWordIds == null) return true;
    if (group != 'daily' && group != 'review') return true;
    return pathWordIds.contains(wordId);
  }

  Future<Map<String, int>> getWordGroupCounts({
    LearningContentType? contentType,
    String? maxLevel,
    Set<String>? pathWordIds,
  }) async {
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
      if (_inPathScope('daily', word.id, pathWordIds) &&
          matchesTodayStudyWord(
            wordId: word.id,
            word: word.word,
            studiedWordIds: todayIds,
            studiedWordTexts: todayWordTexts,
          )) {
        counts['daily'] = counts['daily']! + 1;
      }
      if (_inPathScope('review', word.id, pathWordIds) &&
          (status == 'review' || due)) {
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
    final localProgressFuture = getLocalProgress();
    if (userId == null) return localProgressFuture;
    try {
      final results = await Future.wait<dynamic>([
        _client!
            .from('user_word_progress')
            .select('word_id,status,last_reviewed_at,next_review_at')
            .eq('user_id', userId),
        localProgressFuture,
      ]);
      final rows = results[0] as List;
      final progress = {
        for (final row in rows)
          (row as Map<String, dynamic>)['word_id'] as String:
              Map<String, dynamic>.from(row),
      };
      final localProgress = results[1] as Map<String, Map<String, dynamic>>;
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
      return localProgressFuture;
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
    if (word.contentType == LearningContentType.collocation ||
        word.categoryId == 'collocations') {
      return false;
    }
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

  /// Tek kelimenin cihazdaki ilerlemesi; tüm tabloyu okumadan.
  Future<Map<String, dynamic>?> getLocalProgressFor(String wordId) async {
    final database = await _databaseHelper.db;
    final userId = _client?.auth.currentUser?.id;
    final rows = userId == null
        ? await database.query(
            'local_word_progress',
            where: 'word_id = ?',
            whereArgs: [wordId],
            limit: 1,
          )
        : await database.query(
            'account_word_progress',
            where: 'user_id = ? AND word_id = ?',
            whereArgs: [userId, wordId],
            limit: 1,
          );
    return rows.isEmpty ? null : rows.first;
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

  /// Words for a learning-path stop, in the given order, with as few round
  /// trips as possible: the device catalog first, then one batched request
  /// for anything missing. Looking words up one by one made the stop card's
  /// word chips pop in seconds after the card itself.
  Future<List<VocabularyWord>> getWordsByIds(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final found = <String, VocabularyWord>{};
    try {
      await initialize();
      final database = await _databaseHelper.db;
      final placeholders = List.filled(ids.length, '?').join(',');
      final rows = await database.rawQuery('''
        SELECT w.*, COALESCE(c.name, '') AS category_name
        FROM words w
        LEFT JOIN categories c ON c.id = w.category_id
        WHERE w.id IN ($placeholders) AND w.category_id != 'collocations'
      ''', ids);
      for (final row in rows) {
        final word = _withExtras(VocabularyWord.fromMap(row));
        found[word.id] = word;
      }
    } catch (_) {
      // Fall through to the remote catalog.
    }
    final missing = ids.where((id) => !found.containsKey(id)).toList();
    if (missing.isNotEmpty && _client != null) {
      try {
        // Path word ids are the remote words' ids (the table has no
        // catalog_key column, so a filter on it failed the whole lookup).
        final rows = await _client
            .from('words')
            .select('*, categories(name)')
            .inFilter('id', missing);
        for (final row in rows) {
          if (row['category_id'] == 'collocations') continue;
          found.putIfAbsent(
              row['id'].toString(), () => _withExtras(_fromRemote(row, false)));
        }
      } catch (_) {
        // Show what the device has.
      }
    }
    return [
      for (final id in ids)
        if (found[id] != null) found[id]!,
    ];
  }

  Future<VocabularyWord?> findWordByText(String rawWord) async {
    final candidates = candidateWordForms(rawWord);
    if (candidates.isEmpty) return null;
    try {
      await initialize();
      final database = await _databaseHelper.db;
      final placeholders = List.filled(candidates.length, '?').join(',');
      final rows = await database.rawQuery('''
        SELECT w.*, COALESCE(c.name, '') AS category_name
        FROM words w
        LEFT JOIN categories c ON c.id = w.category_id
        WHERE LOWER(w.word) IN ($placeholders)
          AND w.category_id != 'collocations'
        LIMIT 5
      ''', candidates);
      if (rows.isNotEmpty) {
        final byLower = {
          for (final row in rows)
            (row['word'] as String).trim().toLowerCase(): row,
        };
        for (final candidate in candidates) {
          final match = byLower[candidate];
          if (match != null) {
            return _withExtras(VocabularyWord.fromMap(match));
          }
        }
      }
    } catch (_) {
      // Fall through to remote lookup.
    }

    if (_client != null) {
      try {
        for (final candidate in candidates.take(3)) {
          final row = await _client
              .from('words')
              .select('*, categories(name)')
              .ilike('word', candidate)
              .limit(1)
              .maybeSingle();
          if (row != null && row['category_id'] != 'collocations') {
            return _withExtras(_fromRemote(row, false));
          }
        }
      } catch (_) {
        // Offline or unreachable; caller handles core glossary/fallback.
      }
    }
    return null;
  }

  Future<VocabularyWord?> getWord(String id) async {
    if (_client != null) {
      try {
        var row = await _client
            .from('words')
            .select('*, categories(name)')
            .eq('id', id)
            .maybeSingle();
        if (row == null) {
          // Some databases have no catalog_key column; that must not hide
          // the id lookup above.
          try {
            row = await _client
                .from('words')
                .select('*, categories(name)')
                .eq('catalog_key', id)
                .maybeSingle();
          } catch (_) {}
        }
        if (row != null) {
          if (row['category_id'] == 'collocations') return null;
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
      WHERE w.id = ? AND w.category_id != 'collocations'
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
    _favoritesRequest = null;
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
    _favoritesRequest = null;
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
}

class _TimedRequest<T> {
  _TimedRequest(this.userId, this.future) : createdAt = DateTime.now();

  final String userId;
  final Future<T> future;
  final DateTime createdAt;

  bool isFreshFor(String id, Duration ttl) =>
      userId == id && DateTime.now().difference(createdAt) < ttl;
}
