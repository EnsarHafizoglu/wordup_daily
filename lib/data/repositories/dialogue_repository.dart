import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/cefr.dart';
import '../models/dialogue.dart';
import 'learning_path_repository.dart';

class DialogueRepository {
  static const _favoritesKey = 'dialogue_favorite_ids';
  static const _completedKey = 'dialogue_completed_ids';
  static const _completionHistoryKey = 'dialogue_completion_history';
  static List<Dialogue>? _catalog;
  static const _catalogCacheDuration = Duration(minutes: 5);
  final Map<String, ({DateTime expiresAt, List<Dialogue> value})>
      _catalogCache = {};
  final Map<String, Future<List<Dialogue>>> _catalogLoads = {};

  DialogueRepository([this._client, this._learningPathRepository]);

  final SupabaseClient? _client;
  final LearningPathRepository? _learningPathRepository;

  Future<List<Dialogue>> getDialogues({
    String search = '',
    String? maxLevel,
    bool favoritesOnly = false,
    bool remoteOnly = false,
  }) async {
    final catalog = await _loadCatalog(
      remoteOnly: remoteOnly,
      maxLevel: maxLevel,
    );
    final prefs = await SharedPreferences.getInstance();
    final favorites = prefs.getStringList(_favoritesKey)?.toSet() ?? {};
    final completed = prefs.getStringList(_completedKey)?.toSet() ?? {};
    final remoteProgress = await _loadRemoteProgress();
    final query = search.trim().toLowerCase();
    return catalog
        .map(
      (item) => item.copyWith(
        isFavorite: remoteProgress.containsKey(item.id)
            ? remoteProgress[item.id]!['is_favorite'] as bool? ?? false
            : favorites.contains(item.id),
        isCompleted: remoteProgress[item.id]?['is_completed'] == true ||
            completed.contains(item.id),
      ),
    )
        .where((item) {
      if (maxLevel != null && !isLevelAtOrBelow(item.level, maxLevel)) {
        return false;
      }
      if (favoritesOnly && !item.isFavorite) return false;
      if (query.isEmpty) return true;
      final haystack = [
        item.titleEn,
        item.titleTr,
        item.scenario,
        item.category ?? '',
        ...item.lines.map((line) => '${line.textEn} ${line.textTr}'),
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList()
      ..sort((a, b) {
        final levelOrder = cefrRank(a.level).compareTo(cefrRank(b.level));
        return levelOrder != 0
            ? levelOrder
            : a.sequenceNo.compareTo(b.sequenceNo);
      });
  }

  Future<Dialogue?> getDailyDialogue({
    required String level,
    DateTime? date,
  }) async {
    // Daily dialogue follows curriculum order, not a date-based random index.
    final client = _client;
    final prefs = await SharedPreferences.getInstance();
    final selectedDate = date ?? DateTime.now();
    final dateKey = _dateKey(selectedDate);
    final selectionKey = 'daily_dialogue_${level}_$dateKey';
    final localCompleted =
        prefs.getStringList(_completedKey)?.toSet() ?? <String>{};
    final selectedId = prefs.getString(selectionKey);
    if (selectedId != null) {
      final selected = await getDialogue(selectedId, maxLevel: level);
      if (selected != null) return selected;
    }
    if (client != null) {
      try {
        final eligibleLevels =
            cefrLevels.take(cefrRank(level) + 1).toList(growable: false);
        final rows = await client
            .from('dialogues')
            .select('id')
            .eq('is_active', true)
            .inFilter('level', eligibleLevels)
            .order('level')
            .order('sequence_no');
        final ids = (rows as List)
            .map((row) => (row as Map)['id'].toString())
            .toList(growable: false);
        if (ids.isNotEmpty) {
          final progress = await _loadRemoteProgressForIds(ids);
          for (final id in ids) {
            final completed = progress[id]?['is_completed'] == true ||
                localCompleted.contains(id);
            if (completed) continue;
            final selected = await getDialogue(id, maxLevel: level);
            if (selected != null) {
              await prefs.setString(selectionKey, id);
              return selected;
            }
          }
          // Once the full route is complete, start again from its first item.
          final selected = await getDialogue(ids.first, maxLevel: level);
          if (selected != null) {
            await prefs.setString(selectionKey, ids.first);
            return selected;
          }
        }
      } catch (error) {
        debugPrint('Günlük diyalog seçimi alınamadı: $error');
      }
    }

    final bundled = await _loadBundledCatalog();
    final eligible =
        bundled.where((item) => isLevelAtOrBelow(item.level, level)).toList()
          ..sort((a, b) {
            final levelOrder = cefrRank(a.level).compareTo(cefrRank(b.level));
            return levelOrder != 0
                ? levelOrder
                : a.sequenceNo.compareTo(b.sequenceNo);
          });
    if (eligible.isEmpty) return null;
    for (final dialogue in eligible) {
      if (!localCompleted.contains(dialogue.id)) {
        await prefs.setString(selectionKey, dialogue.id);
        return dialogue;
      }
    }
    await prefs.setString(selectionKey, eligible.first.id);
    return eligible.first;
  }

  Future<Dialogue?> getDialogue(
    String id, {
    String maxLevel = 'A1',
    bool checkAccess = true,
  }) async {
    final client = _client;
    if (client != null && checkAccess) {
      try {
        final unlocked = await _learningPathRepository?.dialogueAccess(
          dialogueId: id,
          levelCap: maxLevel,
        );
        if (unlocked == false) return null;
      } catch (_) {
        // Learning-path dialogues fail closed when their access state cannot
        // be checked. Legacy dialogues remain available through the old path.
        if (int.tryParse(id) != null) return null;
      }
    }
    if (client != null) {
      try {
        final numericId = int.tryParse(id);
        final query = client.from('dialogues').select('*');
        final row = await (numericId == null
                ? query.eq('content_key', id)
                : query.eq('id', numericId))
            .maybeSingle();
        if (row != null) {
          final results = await Future.wait<dynamic>([
            client
                .from('dialogue_lines')
                .select('*')
                .eq('dialogue_id', row['id']),
            client
                .from('dialogue_quiz_questions')
                .select('*')
                .eq('dialogue_id', row['id']),
            _loadRemoteProgressForDialogue(row['id'].toString()),
          ]);
          final base = _fromRemote({
            ...Map<String, dynamic>.from(row),
            'dialogue_lines': results[0],
            'dialogue_quiz_questions': results[1],
          });
          final progress = results[2] as Map<String, dynamic>?;
          final prefs = await SharedPreferences.getInstance();
          return base.copyWith(
            isFavorite: progress?['is_favorite'] as bool? ??
                (prefs.getStringList(_favoritesKey) ?? const []).contains(id),
            isCompleted: progress?['is_completed'] == true ||
                (prefs.getStringList(_completedKey) ?? const [])
                    .contains(base.id),
          );
        }
      } catch (error, stackTrace) {
        debugPrint('Diyalog detayı alınamadı ($id): $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }

    final bundled = await _loadBundledCatalog();
    for (final item in bundled) {
      if (item.id == id) return item;
    }
    return null;
  }

  Future<void> setFavorite(String id, bool isFavorite) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList(_favoritesKey)?.toSet() ?? <String>{};
    if (isFavorite) {
      ids.add(id);
    } else {
      ids.remove(id);
    }
    await prefs.setStringList(_favoritesKey, ids.toList());
    await _saveRemoteProgress(id, isFavorite: isFavorite);
  }

  /// Records a finished dialogue. Replaying a completed dialogue keeps its
  /// first completion date so history and streak counts do not shift.
  Future<void> markCompleted(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList(_completedKey)?.toSet() ?? <String>{};
    final alreadyLocal = !ids.add(id);
    await prefs.setStringList(_completedKey, ids.toList());
    if (!alreadyLocal) {
      final history = _completionHistory(prefs);
      history.putIfAbsent(_dateKey(DateTime.now()), () => <String>{}).add(id);
      await prefs.setString(
        _completionHistoryKey,
        jsonEncode({
          for (final entry in history.entries) entry.key: entry.value.toList(),
        }),
      );
    }
    await _saveRemoteProgress(
      id,
      isCompleted: true,
      completedAt: DateTime.now().toUtc(),
    );
    // Completing a learning-path dialogue unlocks the next one.
    _catalogCache.clear();
  }

  Future<List<Dialogue>> getCompletedDialoguesForDate(DateTime date) async {
    final prefs = await SharedPreferences.getInstance();
    final dateKey = _dateKey(date);
    final ids = _completionHistory(prefs)[dateKey] ?? <String>{};
    final remote = await _loadRemoteProgress();
    for (final entry in remote.entries) {
      final completedAt = DateTime.tryParse(
        entry.value['completed_at'] as String? ?? '',
      );
      if (entry.value['is_completed'] == true &&
          completedAt != null &&
          _dateKey(completedAt.toLocal()) == dateKey) {
        ids.add(entry.key);
      }
    }
    if (ids.isEmpty) return const [];
    final dialogues = await getDialogues();
    return dialogues.where((dialogue) => ids.contains(dialogue.id)).toList();
  }

  Future<bool> isCompletedOnDate(String dialogueId, DateTime date) async {
    final prefs = await SharedPreferences.getInstance();
    final dateKey = _dateKey(date);
    final local = _completionHistory(prefs)[dateKey] ?? <String>{};
    if (local.contains(dialogueId)) return true;

    final progress = await _loadRemoteProgressForDialogue(dialogueId);
    if (progress?['is_completed'] != true) return false;
    final completedAt = DateTime.tryParse(
      progress?['completed_at'] as String? ?? '',
    );
    return completedAt != null && _dateKey(completedAt.toLocal()) == dateKey;
  }

  Future<Map<String, int>> getCompletedDialogueDateCounts() async {
    final prefs = await SharedPreferences.getInstance();
    final completedByDate = _completionHistory(prefs);
    final remote = await _loadRemoteProgress();
    for (final entry in remote.entries) {
      final completedAt = DateTime.tryParse(
        entry.value['completed_at'] as String? ?? '',
      );
      if (entry.value['is_completed'] == true && completedAt != null) {
        completedByDate
            .putIfAbsent(_dateKey(completedAt.toLocal()), () => <String>{})
            .add(entry.key);
      }
    }
    final counts = <String, int>{};
    for (final entry in completedByDate.entries) {
      if (entry.value.isNotEmpty) counts[entry.key] = entry.value.length;
    }
    return counts;
  }

  Map<String, Set<String>> _completionHistory(SharedPreferences prefs) {
    final encoded = prefs.getString(_completionHistoryKey);
    if (encoded == null) return {};
    try {
      return (jsonDecode(encoded) as Map).map((key, value) => MapEntry(
            key.toString(),
            (value as List).map((id) => id.toString()).toSet(),
          ));
    } on FormatException {
      return {};
    }
  }

  String _dateKey(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<List<Dialogue>> _loadCatalog({
    bool remoteOnly = false,
    String? maxLevel,
  }) async {
    final cacheKey = '${remoteOnly ? 'remote' : 'catalog'}|${maxLevel ?? '*'}';
    final cached = _catalogCache[cacheKey];
    if (cached != null && cached.expiresAt.isAfter(DateTime.now())) {
      return cached.value;
    }
    final pending = _catalogLoads[cacheKey];
    if (pending != null) return pending;
    final load = _fetchCatalog(remoteOnly: remoteOnly, maxLevel: maxLevel);
    _catalogLoads[cacheKey] = load;
    try {
      final value = await load;
      _catalogCache[cacheKey] = (
        expiresAt: DateTime.now().add(_catalogCacheDuration),
        value: value,
      );
      return value;
    } finally {
      _catalogLoads.remove(cacheKey);
    }
  }

  Future<List<Dialogue>> _fetchCatalog({
    bool remoteOnly = false,
    String? maxLevel,
  }) async {
    final bundled = await _loadBundledCatalog();
    final client = _client;
    if (client != null) {
      try {
        final rows = await client
            .from('dialogues')
            .select('*')
            .eq('is_active', true)
            .order('level')
            .order('sequence_no');
        final remoteRows = (rows as List)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
        if (_learningPathRepository != null) {
          final userId = client.auth.currentUser?.id;
          final profile = userId == null
              ? null
              : await client
                  .from('profiles')
                  .select('level')
                  .eq('id', userId)
                  .maybeSingle();
          final levelCap = maxLevel ?? profile?['level']?.toString() ?? 'A1';
          final lockedIds = await _learningPathRepository.getLockedDialogueIds(
              levelCap: levelCap);
          remoteRows
              .removeWhere((row) => lockedIds.contains(row['id'].toString()));
        }
        final dialogueIds = remoteRows.map((row) => row['id']).toList();
        final linesByDialogue = <String, List<Map<String, dynamic>>>{};
        final quizzesByDialogue = <String, List<Map<String, dynamic>>>{};

        // Fetch child tables independently. Embedding both relationships in one
        // PostgREST query can fail when its schema cache is stale after a seed.
        for (var start = 0; start < dialogueIds.length; start += 200) {
          final end = (start + 200).clamp(0, dialogueIds.length).toInt();
          final batchIds = dialogueIds.sublist(start, end);
          final childResults = await Future.wait([
            client
                .from('dialogue_lines')
                .select('*')
                .inFilter('dialogue_id', batchIds),
            client
                .from('dialogue_quiz_questions')
                .select('*')
                .inFilter('dialogue_id', batchIds),
          ]);
          for (final item in childResults[0] as List) {
            final child = Map<String, dynamic>.from(item as Map);
            linesByDialogue
                .putIfAbsent(child['dialogue_id'].toString(), () => [])
                .add(child);
          }
          for (final item in childResults[1] as List) {
            final child = Map<String, dynamic>.from(item as Map);
            quizzesByDialogue
                .putIfAbsent(child['dialogue_id'].toString(), () => [])
                .add(child);
          }
        }

        final remote = remoteRows
            .map((row) => _fromRemote({
                  ...row,
                  'dialogue_lines':
                      linesByDialogue[row['id'].toString()] ?? const [],
                  'dialogue_quiz_questions':
                      quizzesByDialogue[row['id'].toString()] ?? const [],
                }))
            .toList()
          ..sort((a, b) {
            final levelOrder = cefrRank(a.level).compareTo(cefrRank(b.level));
            return levelOrder != 0
                ? levelOrder
                : a.sequenceNo.compareTo(b.sequenceNo);
          });
        if (remote.isNotEmpty) {
          if (remoteOnly) return remote;
          final remoteIds = remote.map((item) => item.id).toSet();
          final remoteTitles = remote
              .map((item) => item.titleEn.trim().toLowerCase())
              .where((title) => title.isNotEmpty)
              .toSet();
          final supplemental = bundled.where((item) =>
              !remoteIds.contains(item.id) &&
              !remoteTitles.contains(item.titleEn.trim().toLowerCase()));
          return [...remote, ...supplemental];
        }
      } catch (error, stackTrace) {
        debugPrint('Supabase diyalog kataloğu alınamadı: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }

    return bundled;
  }

  Future<List<Dialogue>> _loadBundledCatalog() async {
    if (_catalog != null) return _catalog!;
    final raw = jsonDecode(
      await rootBundle.loadString('assets/initial_dialogues.json'),
    ) as Map<String, dynamic>;
    _catalog = ((raw['dialogues'] as List?) ?? const [])
        .map((item) => Dialogue.fromMap(item as Map<String, dynamic>))
        .toList();
    return _catalog!;
  }

  Dialogue _fromRemote(Map<String, dynamic> row) {
    List<Map<String, dynamic>> children(String key) =>
        ((row[key] as List?) ?? const [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();

    final lines = children('dialogue_lines')
      ..sort((a, b) => ((a['line_no'] ?? a['order_index']) as num? ?? 0)
          .compareTo((b['line_no'] ?? b['order_index']) as num? ?? 0));
    final quiz = children('dialogue_quiz_questions')
      ..sort((a, b) => ((a['order_index'] ?? a['question_no']) as num? ?? 0)
          .compareTo((b['order_index'] ?? b['question_no']) as num? ?? 0));
    return Dialogue.fromMap({
      ...row,
      'id': row['id'].toString(),
      'title_en': row['title'] ?? row['title_en'],
      'title_tr': row['title_tr'] ?? row['category'] ?? '',
      'scenario': row['description'] ?? row['scenario'] ?? '',
      'linked_word_ids': row['linked_word_keys'] ?? const <String>[],
      'lines': lines,
      'quiz': quiz,
    });
  }

  Future<Map<String, Map<String, dynamic>>> _loadRemoteProgress() async {
    final userId = _client?.auth.currentUser?.id;
    if (_client == null || userId == null) return {};
    try {
      final rows = await _client
          .from('user_dialogue_progress')
          .select('dialogue_id,is_completed,is_favorite,completed_at')
          .eq('user_id', userId);
      return {
        for (final row in rows as List)
          row['dialogue_id'].toString(): Map<String, dynamic>.from(row),
      };
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, Map<String, dynamic>>> _loadRemoteProgressForIds(
    List<String> dialogueIds,
  ) async {
    final userId = _client?.auth.currentUser?.id;
    final numericIds = dialogueIds.map(int.tryParse).whereType<int>().toList();
    if (_client == null || userId == null || numericIds.isEmpty) return {};
    try {
      final rows = await _client
          .from('user_dialogue_progress')
          .select('dialogue_id,is_completed,is_favorite,completed_at')
          .eq('user_id', userId)
          .inFilter('dialogue_id', numericIds);
      return {
        for (final row in rows as List)
          row['dialogue_id'].toString(): Map<String, dynamic>.from(row),
      };
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, dynamic>?> _loadRemoteProgressForDialogue(
    String dialogueId,
  ) async {
    final userId = _client?.auth.currentUser?.id;
    final numericId = int.tryParse(dialogueId);
    if (_client == null || userId == null || numericId == null) return null;
    try {
      final row = await _client
          .from('user_dialogue_progress')
          .select('is_completed,is_favorite,completed_at')
          .eq('user_id', userId)
          .eq('dialogue_id', numericId)
          .maybeSingle();
      return row == null ? null : Map<String, dynamic>.from(row);
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveRemoteProgress(
    String id, {
    bool? isFavorite,
    bool? isCompleted,
    DateTime? completedAt,
  }) async {
    final client = _client;
    final userId = client?.auth.currentUser?.id;
    final numericId = int.tryParse(id);
    if (client == null || userId == null || numericId == null) return;
    try {
      final existing = await client
          .from('user_dialogue_progress')
          .select('is_completed,is_favorite,completed_at')
          .eq('user_id', userId)
          .eq('dialogue_id', numericId)
          .maybeSingle();
      final localCompleted = (await SharedPreferences.getInstance())
              .getStringList(_completedKey)
              ?.contains(id) ??
          false;
      await client.from('user_dialogue_progress').upsert(
        {
          'user_id': userId,
          'dialogue_id': numericId,
          'is_completed': isCompleted ??
              (existing?['is_completed'] as bool? ?? localCompleted),
          'is_favorite':
              isFavorite ?? (existing?['is_favorite'] as bool? ?? false),
          'completed_at': existing?['is_completed'] == true &&
                  existing?['completed_at'] != null
              ? existing!['completed_at']
              : completedAt?.toIso8601String() ?? existing?['completed_at'],
        },
        onConflict: 'user_id,dialogue_id',
      );
    } catch (_) {
      // The device copy remains available if remote progress cannot be saved.
    }
  }
}
