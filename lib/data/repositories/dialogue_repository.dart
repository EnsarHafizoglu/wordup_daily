import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/cefr.dart';
import '../models/dialogue.dart';

class DialogueRepository {
  static const _favoritesKey = 'dialogue_favorite_ids';
  static const _completedKey = 'dialogue_completed_ids';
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
    final query = search.trim().toLowerCase();
    return catalog
        .map(
      (item) => item.copyWith(
        isFavorite: favorites.contains(item.id),
        isCompleted: completed.contains(item.id),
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
        ...item.lines.map((line) => '${line.textEn} ${line.textTr}'),
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList()
      ..sort((a, b) => cefrRank(a.level).compareTo(cefrRank(b.level)));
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
  }

  Future<void> markCompleted(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList(_completedKey)?.toSet() ?? <String>{};
    ids.add(id);
    await prefs.setStringList(_completedKey, ids.toList());
  }

  Future<List<Dialogue>> _loadCatalog() async {
    final client = _client;
    if (client != null) {
      try {
        final rows = await client
            .from('dialogues')
            .select('*, dialogue_lines(*), dialogue_quiz_questions(*)')
            .eq('is_active', true)
            .order('level');
        final remote = (rows as List)
            .map((item) => _fromRemote(Map<String, dynamic>.from(item as Map)))
            .toList()
          ..sort((a, b) => cefrRank(a.level).compareTo(cefrRank(b.level)));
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
          (a['order_index'] as num).compareTo(b['order_index'] as num));
    final questions = children('dialogue_quiz_questions')
      ..sort((a, b) =>
          (a['order_index'] as num).compareTo(b['order_index'] as num));
    return Dialogue.fromMap({
      ...row,
      'linked_word_ids': row['linked_word_keys'] ?? const <String>[],
      'lines': lines,
      'quiz': questions,
    });
  }
}
