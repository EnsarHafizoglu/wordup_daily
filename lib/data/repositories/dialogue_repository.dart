import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/cefr.dart';
import '../models/dialogue.dart';

class DialogueRepository {
  static const _favoritesKey = 'dialogue_favorite_ids';
  static const _completedKey = 'dialogue_completed_ids';
  static const _completionHistoryKey = 'dialogue_completion_history';
  static List<Dialogue>? _catalog;

  DialogueRepository([this._client]);

  final SupabaseClient? _client;

  Future<List<Dialogue>> getDialogues({
    String search = '',
    String? maxLevel,
    bool favoritesOnly = false,
  }) async {
    final catalog = await _loadCatalog();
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
        isCompleted: remoteProgress.containsKey(item.id)
            ? remoteProgress[item.id]!['is_completed'] as bool? ?? false
            : completed.contains(item.id),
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
    final selectedDate = date ?? DateTime.now();
    final client = _client;
    if (client != null) {
      try {
        final schedule = await client
            .from('daily_dialogues')
            .select('dialogue_id')
            .eq('display_date', _dateKey(selectedDate))
            .eq('level', level)
            .maybeSingle();
        final dialogueId = schedule?['dialogue_id']?.toString();
        if (dialogueId != null) {
          final scheduled = await getDialogue(dialogueId);
          if (scheduled != null) return scheduled;
        }
      } catch (_) {
        // Older projects may not have the daily schedule table yet.
      }
    }

    final eligible = await getDialogues(maxLevel: level);
    if (eligible.isEmpty) return null;
    final seed = selectedDate.year * 10000 +
        selectedDate.month * 100 +
        selectedDate.day;
    return eligible[seed % eligible.length];
  }

  Future<Dialogue?> getDialogue(String id) async {
    final items = await getDialogues();
    for (final item in items) {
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

  Future<void> markCompleted(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList(_completedKey)?.toSet() ?? <String>{};
    ids.add(id);
    await prefs.setStringList(_completedKey, ids.toList());
    final history = _completionHistory(prefs);
    history.putIfAbsent(_dateKey(DateTime.now()), () => <String>{}).add(id);
    await prefs.setString(
      _completionHistoryKey,
      jsonEncode({
        for (final entry in history.entries) entry.key: entry.value.toList(),
      }),
    );
    await _saveRemoteProgress(
      id,
      isFavorite: (prefs.getStringList(_favoritesKey) ?? const []).contains(id),
      isCompleted: true,
      completedAt: DateTime.now().toUtc(),
    );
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

  Future<List<Dialogue>> _loadCatalog() async {
    final client = _client;
    if (client != null) {
      try {
        final rows = await client
            .from('dialogues')
            .select('*, dialogue_lines(*)')
            .eq('is_active', true)
            .order('level')
            .order('sequence_no');
        final remote = (rows as List)
            .map((item) => _fromRemote(Map<String, dynamic>.from(item as Map)))
            .toList()
          ..sort((a, b) {
            final levelOrder = cefrRank(a.level).compareTo(cefrRank(b.level));
            return levelOrder != 0
                ? levelOrder
                : a.sequenceNo.compareTo(b.sequenceNo);
          });
        if (remote.isNotEmpty) return remote;
      } catch (_) {
        // Keep bundled dialogues available until the Supabase migration is applied.
      }
    }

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
      ..sort((a, b) =>
          ((a['line_no'] ?? a['order_index']) as num)
              .compareTo((b['line_no'] ?? b['order_index']) as num));
    return Dialogue.fromMap({
      ...row,
      'id': row['id'].toString(),
      'title_en': row['title'] ?? row['title_en'],
      'title_tr': row['title_tr'] ?? row['category'] ?? '',
      'scenario': row['description'] ?? row['scenario'] ?? '',
      'linked_word_ids': row['linked_word_keys'] ?? const <String>[],
      'lines': lines,
      'quiz': const <Map<String, dynamic>>[],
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
          'is_favorite': isFavorite ??
              (existing?['is_favorite'] as bool? ?? false),
          'completed_at': completedAt?.toIso8601String() ??
              existing?['completed_at'],
        },
        onConflict: 'user_id,dialogue_id',
      );
    } catch (_) {
      // The device copy remains available if remote progress cannot be saved.
    }
  }
}
