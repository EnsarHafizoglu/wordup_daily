import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/daily_word_widget_service.dart';
import '../../database/database_helper.dart';
import '../models/vocabulary_word.dart';

class DailyStreakSummary {
  const DailyStreakSummary({
    required this.count,
    required this.goalCompletedToday,
    required this.lastStudyDate,
    required this.studyDateKeys,
  });

  final int count;
  final bool goalCompletedToday;
  final DateTime? lastStudyDate;
  final Set<String> studyDateKeys;
}

/// Persists the words shown by the real home-screen widget and the learner's
/// resumable end-of-day recall session on this device.
class DailyReviewRepository {
  DailyReviewRepository(this._databaseHelper);

  final DatabaseHelper _databaseHelper;

  String? get _userId {
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  String get _eventsTable =>
      _userId == null ? 'daily_study_events' : 'account_daily_study_events';
  String get _exposuresTable =>
      _userId == null ? 'daily_word_exposures' : 'account_daily_word_exposures';
  String get _sessionsTable =>
      _userId == null ? 'daily_quiz_sessions' : 'account_daily_quiz_sessions';
  String get _memoryCompletionsTable => _userId == null
      ? 'daily_memory_game_completions'
      : 'account_daily_memory_game_completions';

  String _scopeWhere(String column) =>
      _userId == null ? '$column = ?' : 'user_id = ? AND $column = ?';

  List<Object?> _scopeArgs(Object? value) =>
      _userId == null ? [value] : [_userId, value];

  Map<String, Object?> _scopeRow(Map<String, Object?> values) => {
        if (_userId != null) 'user_id': _userId,
        ...values,
      };

  static String dateKey([DateTime? value]) {
    final date = value ?? DateTime.now();
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  Future<void> syncWidgetExposures() async {
    try {
      final ids = await DailyWordWidgetService.todayShownWordIds;
      if (ids.isEmpty) return;
      await recordExposures(ids);
    } on Exception {
      // Widget storage is optional; vocabulary groups must still load when
      // the platform widget channel is unavailable.
    }
  }

  Future<void> recordExposures(Iterable<String> ids) async {
    final uniqueIds = ids.where((id) => id.isNotEmpty).toSet();
    if (uniqueIds.isEmpty) return;
    final database = await _databaseHelper.db;
    final today = dateKey();
    final now = DateTime.now().toUtc().toIso8601String();
    await database.transaction((txn) async {
      for (final id in uniqueIds) {
        await txn.insert(
          _exposuresTable,
          _scopeRow({
            'exposure_date': today,
            'word_id': id,
            'first_seen_at': now,
          }),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
  }

  Future<int> getTodayNewWordCount() async {
    final database = await _databaseHelper.db;
    final today = dateKey();
    final rows = await database.rawQuery('''
      SELECT COUNT(DISTINCT word_id) AS total FROM $_eventsTable
      WHERE ${_userId == null ? '' : 'user_id = ? AND '}study_date = ? AND is_new = 1
    ''', [..._scopeArgs(today)]);
    return (rows.first['total'] as int?) ?? 0;
  }

  Future<int> getTodayStudyWordCount() async {
    final database = await _databaseHelper.db;
    final rows = await database.rawQuery('''
      SELECT COUNT(DISTINCT word_id) AS total FROM $_eventsTable
      WHERE ${_userId == null ? '' : 'user_id = ? AND '}study_date = ?
    ''', [..._scopeArgs(dateKey())]);
    return (rows.first['total'] as int?) ?? 0;
  }

  Future<DailyStreakSummary> getStreakSummary({
    required int dailyGoal,
    DateTime? at,
    Iterable<String> additionalGoalCompletedDateKeys = const [],
  }) async {
    final database = await _databaseHelper.db;
    final rows = await database.rawQuery('''
      SELECT study_date, COUNT(DISTINCT word_id) AS new_word_count
      FROM $_eventsTable
      WHERE ${_userId == null ? '' : 'user_id = ? AND '}is_new = 1
      GROUP BY study_date
    ''', _userId == null ? [] : [_userId]);
    final goalCompletedDateKeys = rows
        .where((row) => (row['new_word_count'] as int? ?? 0) >= dailyGoal)
        .map((row) => row['study_date'] as String? ?? '')
        .where((date) => date.isNotEmpty)
        .followedBy(additionalGoalCompletedDateKeys)
        .toSet();
    final now = at ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayKey = dateKey(today);
    final goalCompletedToday = goalCompletedDateKeys.contains(todayKey);
    final latest = goalCompletedDateKeys.isEmpty
        ? null
        : DateTime.tryParse(
            goalCompletedDateKeys.reduce((a, b) => a.compareTo(b) > 0 ? a : b));

    var cursor = goalCompletedToday
        ? today
        : DateTime(today.year, today.month, today.day - 1);
    if (!goalCompletedDateKeys.contains(dateKey(cursor))) {
      return DailyStreakSummary(
        count: 0,
        goalCompletedToday: goalCompletedToday,
        lastStudyDate: latest,
        studyDateKeys: goalCompletedDateKeys,
      );
    }

    var count = 0;
    while (goalCompletedDateKeys.contains(dateKey(cursor))) {
      count++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return DailyStreakSummary(
      count: count,
      goalCompletedToday: goalCompletedToday,
      lastStudyDate: latest,
      studyDateKeys: goalCompletedDateKeys,
    );
  }

  Future<DailyStreakSummary> syncWidgetProgress({
    required int dailyGoal,
    Iterable<String> additionalGoalCompletedDateKeys = const [],
    int? studyCountOverride,
  }) async {
    final count = studyCountOverride ?? await getTodayNewWordCount();
    final streak = await getStreakSummary(
      dailyGoal: dailyGoal,
      additionalGoalCompletedDateKeys: additionalGoalCompletedDateKeys,
    );
    await DailyWordWidgetService.updateProgress(
      studyCount: count,
      dailyGoal: dailyGoal,
      streakCount: streak.count,
      lastStudyDate: streak.lastStudyDate,
    );
    return streak;
  }

  Future<void> recordStudyEvent({
    required String wordId,
    required bool isNew,
    String? wordText,
    DateTime? at,
  }) async {
    final database = await _databaseHelper.db;
    final now = at ?? DateTime.now();
    var storedWordId = wordId;
    if (wordText != null) {
      final localWord = await database.query(
        'words',
        columns: ['id'],
        where: 'word = ? COLLATE NOCASE',
        whereArgs: [wordText.trim()],
        limit: 1,
      );
      if (localWord.isNotEmpty) {
        storedWordId = localWord.first['id'] as String;
      }
    }
    await database.insert(
      _eventsTable,
      _scopeRow({
        'study_date': dateKey(now),
        'word_id': storedWordId,
        'is_new': isNew ? 1 : 0,
        'studied_at': now.toUtc().toIso8601String(),
      }),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> remapStudyEventWordId({
    required String oldWordId,
    required String newWordId,
  }) async {
    if (oldWordId == newWordId) return;
    final database = await _databaseHelper.db;
    final eventsTable = _eventsTable;
    final exposuresTable = _exposuresTable;
    final userId = _userId;
    final eventKeyWhere = userId == null
        ? 'study_date = ? AND word_id = ?'
        : 'user_id = ? AND study_date = ? AND word_id = ?';
    final exposureKeyWhere = userId == null
        ? 'exposure_date = ? AND word_id = ?'
        : 'user_id = ? AND exposure_date = ? AND word_id = ?';
    await database.transaction((txn) async {
      final oldEvents = await txn.query(
        eventsTable,
        where: _userId == null ? 'word_id = ?' : 'user_id = ? AND word_id = ?',
        whereArgs: _userId == null ? [oldWordId] : [_userId, oldWordId],
      );
      for (final event in oldEvents) {
        final studyDate = event['study_date'] as String;
        final existing = await txn.query(
          eventsTable,
          where: eventKeyWhere,
          whereArgs: userId == null
              ? [studyDate, newWordId]
              : [userId, studyDate, newWordId],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.update(
            eventsTable,
            {'word_id': newWordId},
            where: eventKeyWhere,
            whereArgs: userId == null
                ? [studyDate, oldWordId]
                : [userId, studyDate, oldWordId],
          );
        } else {
          final existingEvent = existing.first;
          final oldStudiedAt = DateTime.parse(event['studied_at'] as String);
          final existingStudiedAt =
              DateTime.parse(existingEvent['studied_at'] as String);
          await txn.update(
            eventsTable,
            {
              'is_new': (event['is_new'] as int) == 1 ||
                      (existingEvent['is_new'] as int) == 1
                  ? 1
                  : 0,
              'studied_at': (oldStudiedAt.isBefore(existingStudiedAt)
                      ? oldStudiedAt
                      : existingStudiedAt)
                  .toUtc()
                  .toIso8601String(),
            },
            where: eventKeyWhere,
            whereArgs: userId == null
                ? [studyDate, newWordId]
                : [userId, studyDate, newWordId],
          );
          await txn.delete(
            eventsTable,
            where: eventKeyWhere,
            whereArgs: userId == null
                ? [studyDate, oldWordId]
                : [userId, studyDate, oldWordId],
          );
        }
      }

      final oldExposures = await txn.query(
        exposuresTable,
        where: _userId == null ? 'word_id = ?' : 'user_id = ? AND word_id = ?',
        whereArgs: _userId == null ? [oldWordId] : [_userId, oldWordId],
      );
      for (final exposure in oldExposures) {
        final exposureDate = exposure['exposure_date'] as String;
        final existing = await txn.query(
          exposuresTable,
          where: exposureKeyWhere,
          whereArgs: userId == null
              ? [exposureDate, newWordId]
              : [userId, exposureDate, newWordId],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.update(
            exposuresTable,
            {'word_id': newWordId},
            where: exposureKeyWhere,
            whereArgs: userId == null
                ? [exposureDate, oldWordId]
                : [userId, exposureDate, oldWordId],
          );
        } else {
          await txn.delete(
            exposuresTable,
            where: exposureKeyWhere,
            whereArgs: userId == null
                ? [exposureDate, oldWordId]
                : [userId, exposureDate, oldWordId],
          );
        }
      }
    });
  }

  Future<void> recordMatchingGameResult({
    required int correctPairs,
    required int wrongAttempts,
    required int durationSeconds,
  }) async {
    final database = await _databaseHelper.db;
    final now = DateTime.now();
    await database.transaction((txn) async {
      await txn.insert(
          _userId == null
              ? 'matching_game_results'
              : 'account_matching_game_results',
          _scopeRow({
            'completed_at': now.toUtc().toIso8601String(),
            'correct_pairs': correctPairs,
            'wrong_attempts': wrongAttempts,
            'duration_seconds': durationSeconds,
          }));
      await txn.insert(
        _memoryCompletionsTable,
        _scopeRow({
          'game_date': dateKey(now),
          'completed_at': now.toUtc().toIso8601String(),
          'correct_pairs': correctPairs,
          'wrong_attempts': wrongAttempts,
          'duration_seconds': durationSeconds,
        }),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<bool> hasPlayedMemoryGameToday() async {
    final database = await _databaseHelper.db;
    final rows = await database.query(
      _memoryCompletionsTable,
      columns: ['game_date'],
      where: _scopeWhere('game_date'),
      whereArgs: _scopeArgs(dateKey()),
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<List<VocabularyWord>> getTodayStudyWords() async {
    final database = await _databaseHelper.db;
    final rows = await database.rawQuery('''
      SELECT DISTINCT w.*, 'Genel' AS category_name
      FROM $_eventsTable e
      JOIN words w ON w.id = e.word_id
      WHERE ${_userId == null ? '' : 'e.user_id = ? AND '}e.study_date = ?
      ORDER BY e.studied_at ASC
    ''', _scopeArgs(dateKey()));
    return rows.map(VocabularyWord.fromMap).toList();
  }

  Future<Set<String>> getSeenWordIds() async {
    final database = await _databaseHelper.db;
    final rows = await database.rawQuery(
      'SELECT DISTINCT word_id FROM $_exposuresTable'
      '${_userId == null ? '' : ' WHERE user_id = ?'}',
      _userId == null ? [] : [_userId],
    );
    return rows.map((row) => row['word_id'] as String).toSet();
  }

  Future<Set<String>> getTodaySeenWordIds() async {
    final database = await _databaseHelper.db;
    final today = dateKey();
    final rows = await database.rawQuery('''
      SELECT word_id FROM $_exposuresTable WHERE ${_userId == null ? '' : 'user_id = ? AND '}exposure_date = ?
      UNION
      SELECT word_id FROM $_eventsTable WHERE ${_userId == null ? '' : 'user_id = ? AND '}study_date = ?
    ''', [
      ..._scopeArgs(today),
      ..._scopeArgs(today),
    ]);
    return rows.map((row) => row['word_id'] as String).toSet();
  }

  Future<List<VocabularyWord>> getTodayWords() async {
    return getWords((await getTodaySeenWordIds()).toList());
  }

  Future<List<VocabularyWord>> getWords(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final database = await _databaseHelper.db;
    final placeholders = List.filled(ids.length, '?').join(', ');
    final rows = await database.rawQuery('''
      SELECT w.*, c.name AS category_name
      FROM words w
      JOIN categories c ON c.id = w.category_id
      WHERE w.id IN ($placeholders)
    ''', ids);
    final byId = {for (final row in rows) row['id'] as String: row};
    return ids
        .where(byId.containsKey)
        .map((id) => VocabularyWord.fromMap(byId[id]!))
        .toList();
  }

  Future<Map<String, dynamic>?> latestUnfinishedSession() async {
    final database = await _databaseHelper.db;
    final rows = await database.query(
      _sessionsTable,
      where:
          "${_userId == null ? '' : 'user_id = ? AND '}status = 'in_progress'",
      whereArgs: _userId == null ? null : [_userId],
      orderBy: 'quiz_date DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : _decodeSession(rows.first);
  }

  Future<Map<String, dynamic>?> getTodaySession() async {
    final database = await _databaseHelper.db;
    final rows = await database.query(
      _sessionsTable,
      where: _scopeWhere('quiz_date'),
      whereArgs: _scopeArgs(dateKey()),
      limit: 1,
    );
    return rows.isEmpty ? null : _decodeSession(rows.first);
  }

  Future<Map<String, dynamic>> createTodaySession(
    List<VocabularyWord> words,
  ) async {
    final database = await _databaseHelper.db;
    final now = DateTime.now().toUtc().toIso8601String();
    final row = <String, Object?>{
      if (_userId != null) 'user_id': _userId,
      'quiz_date': dateKey(),
      'word_ids_json': jsonEncode(words.map((word) => word.id).toList()),
      'answers_json': '{}',
      'current_index': 0,
      'answer_revealed': 0,
      'status': 'in_progress',
      'updated_at': now,
    };
    await database.insert(
      _sessionsTable,
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return _decodeSession(row);
  }

  Future<void> saveSession(Map<String, dynamic> session) async {
    final database = await _databaseHelper.db;
    await database.update(
      _sessionsTable,
      {
        'answers_json': jsonEncode(session['answers']),
        'current_index': session['current_index'],
        'answer_revealed': session['answer_revealed'] == true ? 1 : 0,
        'status': session['status'],
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: _scopeWhere('quiz_date'),
      whereArgs: _scopeArgs(session['quiz_date']),
    );
  }

  Map<String, dynamic> _decodeSession(Map<String, Object?> row) => {
        'quiz_date': row['quiz_date'] as String,
        'word_ids':
            (jsonDecode(row['word_ids_json'] as String) as List).cast<String>(),
        'answers': Map<String, bool>.from(
          jsonDecode(row['answers_json'] as String) as Map,
        ),
        'current_index': row['current_index'] as int,
        'answer_revealed': (row['answer_revealed'] as int) == 1,
        'status': row['status'] as String,
      };
}
