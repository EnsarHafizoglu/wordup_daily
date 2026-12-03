import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/learning_unit.dart';
import 'vocabulary_repository.dart';

class LearningPathRepository {
  LearningPathRepository(this._client, this._vocabularyRepository);

  final SupabaseClient _client;
  final VocabularyRepository _vocabularyRepository;

  static const _learnedStatuses = {'learning', 'review', 'mastered'};
  static const _pageSize = 1000;

  /// The path's content (stops, their words and dialogue titles) changes only
  /// when new content is published, so it is fetched once per app run.
  static final _contentCache = <String, Future<_PathContent>>{};

  /// Supabase returns at most 1000 rows per request; read every page.
  static Future<List<Map<String, dynamic>>> _readAll(
    PostgrestTransformBuilder<List<Map<String, dynamic>>> Function(
            int from, int to)
        page,
  ) async {
    final rows = <Map<String, dynamic>>[];
    for (var from = 0;; from += _pageSize) {
      final batch = await page(from, from + _pageSize - 1);
      rows.addAll(batch.map(Map<String, dynamic>.from));
      if (batch.length < _pageSize) return rows;
    }
  }

  Future<_PathContent> _loadContent(List<String> levels) {
    final key = levels.join(',');
    final cached = _contentCache[key];
    if (cached != null) return cached;
    final request = () async {
      final units = await _readAll((from, to) => _client
          .from('learning_units')
          .select('id,level_code,sequence_no,dialogue_id')
          .inFilter('level_code', levels)
          .order('id')
          .range(from, to));
      final unitIds = units.map((row) => row['id'].toString()).toSet();
      final dialogueIds = units
          .map((row) => row['dialogue_id'])
          .where((id) => id != null)
          .toList();
      final results = await Future.wait<List<Map<String, dynamic>>>([
        _readAll((from, to) => _client
            .from('learning_unit_words')
            .select('unit_id,word_id,sequence_no')
            .order('unit_id')
            .order('sequence_no')
            .range(from, to)),
        dialogueIds.isEmpty
            ? Future.value(const [])
            : _readAll((from, to) => _client
                .from('dialogues')
                .select('id,title,title_tr,category,description')
                .inFilter('id', dialogueIds)
                .order('id')
                .range(from, to)).catchError((_) => <Map<String, dynamic>>[]),
      ]);
      return _PathContent(
        units: units,
        unitWords: results[0]
            .where((row) => unitIds.contains(row['unit_id'].toString()))
            .toList(),
        dialogues: results[1],
      );
    }();
    _contentCache[key] = request;
    // A failed request should not be remembered.
    request.catchError((Object _) {
      _contentCache.remove(key);
      return _PathContent.empty;
    });
    return request;
  }

  static const _completedDialoguesKey = 'dialogue_completed_ids';
  static const _completionHistoryKey = 'dialogue_completion_history';

  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Dialogues this device recorded as first finished today.
  static Set<String> _localCompletedToday(SharedPreferences prefs) {
    final encoded = prefs.getString(_completionHistoryKey);
    if (encoded == null) return {};
    try {
      final history = jsonDecode(encoded) as Map;
      final today = history[_dateKey(DateTime.now())];
      return today is List ? today.map((id) => id.toString()).toSet() : {};
    } on FormatException {
      return {};
    }
  }

  void _syncCompletedDialogues(String userId, Set<String> dialogueIds) {
    final rows = [
      for (final id in dialogueIds)
        if (int.tryParse(id) != null)
          {
            'user_id': userId,
            'dialogue_id': int.parse(id),
            'is_completed': true,
            'completed_at': DateTime.now().toUtc().toIso8601String(),
          },
    ];
    if (rows.isEmpty) return;
    _client
        .from('user_dialogue_progress')
        .upsert(rows, onConflict: 'user_id,dialogue_id')
        .then((_) {}, onError: (_) {});
  }

  Future<LearningPathSnapshot> getPath({required String startLevel}) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      return LearningPathSnapshot(
        startLevel: startLevel,
        steps: const [],
        requiresSignIn: true,
      );
    }

    final levelRows = (await _client
            .from('dialogue_levels')
            .select('code,sort_order')
            .eq('is_active', true)
            .order('sort_order') as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
    final levelOrder = <String, int>{
      for (final row in levelRows)
        row['code'].toString(): (row['sort_order'] as num).toInt(),
    };
    // The path starts at the learner's own level and continues upwards.
    // Lower levels are treated as already known, so they never block.
    final startOrder = levelOrder[startLevel];
    if (startOrder == null) {
      return LearningPathSnapshot(startLevel: startLevel, steps: const []);
    }
    final includedLevels = levelOrder.entries
        .where((entry) => entry.value >= startOrder)
        .map((entry) => entry.key)
        .toList();
    if (includedLevels.isEmpty) {
      return LearningPathSnapshot(startLevel: startLevel, steps: const []);
    }

    final content = await _loadContent(includedLevels);
    final unitRows = [...content.units]..sort((a, b) {
        final levelComparison = (levelOrder[a['level_code']] ?? 0).compareTo(
          levelOrder[b['level_code']] ?? 0,
        );
        if (levelComparison != 0) return levelComparison;
        return (a['sequence_no'] as num).compareTo(b['sequence_no'] as num);
      });
    if (unitRows.isEmpty) {
      return LearningPathSnapshot(startLevel: startLevel, steps: const []);
    }

    final dialogueIds = unitRows
        .map((row) => row['dialogue_id'])
        .where((id) => id != null)
        .toList();
    final lookups = await Future.wait<dynamic>([
      _readAll((from, to) => _client
          .from('user_dialogue_progress')
          .select('dialogue_id,is_completed,completed_at')
          .eq('user_id', userId)
          .order('dialogue_id')
          .range(from, to)),
      SharedPreferences.getInstance(),
    ]);
    final wordRows = [...content.unitWords];
    wordRows.sort(
        (a, b) => (a['sequence_no'] as num).compareTo(b['sequence_no'] as num));
    final wordIds = wordRows.map((row) => row['word_id'].toString()).toSet();

    final learnedIds = <String>{};
    if (wordIds.isNotEmpty) {
      // Every path word can be in play, so read the learner's whole progress
      // instead of sending thousands of ids in the request URL.
      final remoteProgress = (await _readAll((from, to) => _client
              .from('user_word_progress')
              .select('word_id,status')
              .eq('user_id', userId)
              .order('word_id')
              .range(from, to)))
          .where((row) => wordIds.contains(row['word_id'].toString()));
      learnedIds.addAll(
        remoteProgress
            .where((row) => _learnedStatuses.contains(row['status']))
            .map((row) => row['word_id'].toString()),
      );
      final localProgress = await _vocabularyRepository.getLocalProgress();
      for (final wordId in wordIds) {
        if (_learnedStatuses.contains(localProgress[wordId]?['status'])) {
          learnedIds.add(wordId);
        }
      }
    }

    final remoteRows = (lookups[0] as List<Map<String, dynamic>>)
        .where((row) => row['is_completed'] == true)
        .toList();
    final remoteCompleted =
        remoteRows.map((row) => row['dialogue_id'].toString()).toSet();
    // One new stop a day: a stop finished today keeps the next one closed
    // until local midnight. The server's completion time wins; the device
    // date is used only for a finish that has not reached the server yet.
    final todayKey = _dateKey(DateTime.now());
    final completedTodayIds = <String>{
      for (final row in remoteRows)
        if (DateTime.tryParse(row['completed_at']?.toString() ?? '')
            case final at? when _dateKey(at.toLocal()) == todayKey)
          row['dialogue_id'].toString(),
    };
    // A dialogue finished while offline is stored on the device first. Count
    // it here so the next stop opens, and push it to the server again.
    final prefs = lookups[1] as SharedPreferences;
    final localCompleted =
        prefs.getStringList(_completedDialoguesKey)?.toSet() ?? <String>{};
    final pathDialogueIds = dialogueIds.map((id) => id.toString()).toSet();
    final unsynced = localCompleted
        .intersection(pathDialogueIds)
        .difference(remoteCompleted);
    if (unsynced.isNotEmpty) _syncCompletedDialogues(userId, unsynced);
    final completedDialogueIds = {
      ...remoteCompleted,
      ...localCompleted.intersection(pathDialogueIds),
    };
    completedTodayIds.addAll(
      _localCompletedToday(prefs).difference(remoteCompleted),
    );
    final dialogueInfo = <String, Map<String, dynamic>>{
      for (final row in content.dialogues) row['id'].toString(): row,
    };

    final wordIdsByUnit = <String, List<String>>{};
    for (final row in wordRows) {
      wordIdsByUnit
          .putIfAbsent(row['unit_id'].toString(), () => <String>[])
          .add(row['word_id'].toString());
    }

    final steps = <LearningUnitStep>[];
    var previousDialogueCompleted = true;
    var previousCompletedToday = false;
    for (final row in unitRows) {
      final unitId = row['id'].toString();
      final dialogueId = row['dialogue_id']?.toString() ?? '';
      final ids = wordIdsByUnit[unitId] ?? const <String>[];
      final learnedForUnit = ids.where(learnedIds.contains).toSet();
      // The learning-unit FK is enough to identify an associated dialogue.
      // Locked dialogue rows are hidden by RLS, so do not query their content
      // just to decide whether the unit's words are available.
      final hasDialogue = dialogueId.isNotEmpty;
      final wordsComplete =
          ids.isNotEmpty && learnedForUnit.length == ids.length;
      final dialogueCompleted = completedDialogueIds.contains(dialogueId);
      final waitsForTomorrow = previousDialogueCompleted &&
          previousCompletedToday &&
          !dialogueCompleted;
      final wordsUnlocked =
          previousDialogueCompleted && hasDialogue && !waitsForTomorrow;
      // A finished dialogue stays open for replay even if a word later drops
      // back to "new" after a reset.
      final dialogueUnlocked =
          dialogueCompleted || (wordsUnlocked && wordsComplete);
      final info = dialogueInfo[dialogueId];

      steps.add(LearningUnitStep(
        id: unitId,
        levelCode: row['level_code'].toString(),
        sequenceNo: (row['sequence_no'] as num).toInt(),
        dialogueId: dialogueId,
        titleEn: (info?['title'] as String?)?.trim() ?? '',
        titleTr: (info?['title_tr'] as String?)?.trim() ?? '',
        category: (info?['category'] as String?)?.trim() ?? '',
        description: (info?['description'] as String?)?.trim() ?? '',
        wordIds: List.unmodifiable(ids),
        learnedWordIds: Set.unmodifiable(learnedForUnit),
        wordsUnlocked: wordsUnlocked,
        wordsComplete: wordsComplete,
        dialogueUnlocked: dialogueUnlocked,
        dialogueCompleted: dialogueCompleted,
        hasDialogue: hasDialogue,
        waitsForTomorrow: waitsForTomorrow,
      ));
      previousDialogueCompleted = dialogueCompleted && hasDialogue;
      previousCompletedToday = completedTodayIds.contains(dialogueId);
    }

    return LearningPathSnapshot(
      startLevel: startLevel,
      steps: List.unmodifiable(steps),
    );
  }

  Future<List<String>> getStudyableWordIds({required String startLevel}) async {
    final path = await getPath(startLevel: startLevel);
    return path.studyableWordIds.toSet().toList();
  }

  Future<List<String>> getUnlearnedWordIds({
    required String unitId,
    required String startLevel,
  }) async {
    final path = await getPath(startLevel: startLevel);
    final step = path.step(unitId);
    if (step == null || !step.wordsUnlocked || !step.hasDialogue) {
      return const [];
    }
    return step.unlearnedWordIds;
  }

  /// Path dialogues the learner cannot open yet. Dialogues of levels below
  /// the learner's are not on the path and stay open.
  Future<Set<String>> getLockedDialogueIds({
    required String startLevel,
  }) async {
    final path = await getPath(startLevel: startLevel);
    return path.steps
        .where((step) => !step.dialogueUnlocked)
        .map((step) => step.dialogueId)
        .toSet();
  }

  /// The learning-path stop that owns [dialogueId], with the stop after it.
  /// Returns null when the dialogue is not part of the learning path.
  Future<({LearningUnitStep step, LearningUnitStep? next})?> stepForDialogue({
    required String dialogueId,
    required String startLevel,
  }) async {
    final path = await getPath(startLevel: startLevel);
    for (var index = 0; index < path.steps.length; index++) {
      final step = path.steps[index];
      if (step.dialogueId != dialogueId) continue;
      return (
        step: step,
        next: index + 1 < path.steps.length ? path.steps[index + 1] : null,
      );
    }
    // Not on the learner's path: a lower level, which is open to everyone.
    return null;
  }

  Future<bool?> dialogueAccess({
    required String dialogueId,
    required String startLevel,
  }) async {
    final path = await getPath(startLevel: startLevel);
    for (final step in path.steps) {
      if (step.dialogueId == dialogueId) return step.dialogueUnlocked;
    }
    // Not on the learner's path: a lower level or not a path dialogue.
    return null;
  }
}

class _PathContent {
  const _PathContent({
    required this.units,
    required this.unitWords,
    required this.dialogues,
  });

  static const empty = _PathContent(units: [], unitWords: [], dialogues: []);

  final List<Map<String, dynamic>> units;
  final List<Map<String, dynamic>> unitWords;
  final List<Map<String, dynamic>> dialogues;
}

class LearningPathLockedException implements Exception {
  const LearningPathLockedException();
}
