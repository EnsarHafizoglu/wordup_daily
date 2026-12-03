import 'dart:convert';
import 'dart:io';

import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/vocabulary_word.dart';
import 'widget_word_selector.dart';

class DailyWordWidgetService {
  DailyWordWidgetService._();

  static const appGroup = 'group.com.wordupdaily.wordupDaily';
  static const defaultMode = 'smart';
  static const defaultIntervalHours = 2;
  static const intervalOptions = [1, 2, 4, 0]; // 0 = manual
  static const modeOptions = ['daily', 'smart', 'review'];
  static const _androidProviders = [
    'com.wordupdaily.wordup_daily.widget.WordUpExampleWidgetProvider',
    'com.wordupdaily.wordup_daily.widget.WordUpMinimalWidgetProvider',
    'com.wordupdaily.wordup_daily.widget.WordUpJournalWidgetProvider',
    'com.wordupdaily.wordup_daily.widget.WordUpRecallWidgetProvider',
  ];

  static Future<void> _prepare() async {
    if (Platform.isIOS) await HomeWidget.setAppGroupId(appGroup);
    final appPreferences = await SharedPreferences.getInstance();
    await HomeWidget.saveWidgetData<String>(
      'widget_mode',
      await HomeWidget.getWidgetData<String>('widget_mode') ?? defaultMode,
    );
    await HomeWidget.saveWidgetData<String>(
      'widget_theme_mode',
      appPreferences.getString('theme_mode_v2') ?? 'light',
    );
    await HomeWidget.saveWidgetData<int>(
      'widget_interval_hours',
      await HomeWidget.getWidgetData<int>('widget_interval_hours') ??
          defaultIntervalHours,
    );
    await HomeWidget.saveWidgetData<int>(
      'widget_daily_goal',
      await HomeWidget.getWidgetData<int>('widget_daily_goal') ?? 10,
    );
  }

  static Future<void> updateThemeMode(String mode) async {
    await _prepare();
    await HomeWidget.saveWidgetData<String>(
      'widget_theme_mode',
      mode == 'dark' ? 'dark' : 'light',
    );
    await _refreshWidgets();
  }

  static Future<void> initialize(
    List<VocabularyWord> words, {
    Map<String, Map<String, dynamic>> progress = const {},
    String level = 'A1',
    int dailyGoal = 10,
  }) async {
    await _prepare();
    await HomeWidget.saveWidgetData<int>('widget_daily_goal', dailyGoal);
    await HomeWidget.saveWidgetData<String>('widget_level', level);
    await _writeCatalog(words, progress);
    await _selectIfNeeded(words, progress, level, dailyGoal);
    await _refreshWidgets();
  }

  static Future<void> refreshCatalog(
    List<VocabularyWord> words, {
    Map<String, Map<String, dynamic>> progress = const {},
    String? level,
    int? dailyGoal,
  }) async {
    await _prepare();
    if (level != null) {
      await HomeWidget.saveWidgetData<String>('widget_level', level);
    }
    await _writeCatalog(words, progress);
    final resolvedLevel =
        level ?? await HomeWidget.getWidgetData<String>('widget_level') ?? 'A1';
    final resolvedGoal = dailyGoal ??
        await HomeWidget.getWidgetData<int>('widget_daily_goal') ??
        10;
    await _selectIfNeeded(words, progress, resolvedLevel, resolvedGoal);
    await _refreshWidgets();
  }

  static Future<void> updateProgress({
    required int studyCount,
    required int dailyGoal,
    required int streakCount,
    DateTime? lastStudyDate,
  }) async {
    await _prepare();
    await HomeWidget.saveWidgetData<int>('widget_study_count', studyCount);
    await HomeWidget.saveWidgetData<int>('widget_daily_goal', dailyGoal);
    await HomeWidget.saveWidgetData<String>(
      'widget_study_date',
      _dayKey(DateTime.now()),
    );
    await HomeWidget.saveWidgetData<int>('widget_streak_count', streakCount);
    await HomeWidget.saveWidgetData<String>(
      'widget_streak_last_study_date',
      lastStudyDate == null ? '' : _dayKey(lastStudyDate),
    );
    await _refreshWidgets();
  }

  static Future<void> resetAccountState() async {
    await _prepare();
    const emptyLists = [
      'widget_seen_word_ids',
      'widget_recent_ids',
      'widget_shown_today',
      'widget_new_shown_today',
      'widget_selection_order',
    ];
    for (final key in emptyLists) {
      await HomeWidget.saveWidgetData<String>(key, '[]');
    }
    const emptyValues = [
      'widget_shown_date',
      'widget_new_shown_date',
      'widget_current_word_id',
      'widget_selected_at',
      'widget_next_change_at',
      'widget_study_date',
      'widget_streak_last_study_date',
    ];
    for (final key in emptyValues) {
      await HomeWidget.saveWidgetData<String>(key, '');
    }
    await HomeWidget.saveWidgetData<int>('widget_study_count', 0);
    await HomeWidget.saveWidgetData<int>('widget_streak_count', 0);
    await HomeWidget.saveWidgetData<bool>('widget_recall_revealed', false);
    await HomeWidget.saveWidgetData<bool>('widget_surprise_revealed', false);
    await _refreshWidgets();
  }

  static Future<void> mergeSeenWordIds(Set<String> ids) async {
    await _prepare();
    final seen = _stringList(
      await HomeWidget.getWidgetData<String>('widget_seen_word_ids') ?? '[]',
    )..addAll(ids);
    await HomeWidget.saveWidgetData<String>(
      'widget_seen_word_ids',
      jsonEncode(seen.toSet().toList()),
    );
  }

  static Future<int> get intervalHours async =>
      await HomeWidget.getWidgetData<int>('widget_interval_hours') ??
      defaultIntervalHours;

  static Future<String> get mode async =>
      await HomeWidget.getWidgetData<String>('widget_mode') ?? defaultMode;

  static Future<void> configure({
    String? mode,
    int? intervalHours,
    String? level,
    int? dailyGoal,
  }) async {
    await _prepare();
    var changed = false;
    if (mode != null && modeOptions.contains(mode)) {
      changed = changed || mode != await DailyWordWidgetService.mode;
      await HomeWidget.saveWidgetData<String>('widget_mode', mode);
    }
    if (intervalHours != null && intervalOptions.contains(intervalHours)) {
      changed = changed ||
          intervalHours != await DailyWordWidgetService.intervalHours;
      await HomeWidget.saveWidgetData<int>(
          'widget_interval_hours', intervalHours);
    }
    if (level != null) {
      changed = changed ||
          level !=
              (await HomeWidget.getWidgetData<String>('widget_level') ?? '');
      await HomeWidget.saveWidgetData<String>('widget_level', level);
    }
    if (dailyGoal != null) {
      changed = changed ||
          dailyGoal !=
              (await HomeWidget.getWidgetData<int>('widget_daily_goal') ?? 10);
      await HomeWidget.saveWidgetData<int>('widget_daily_goal', dailyGoal);
    }
    final words = _decodeWords(
      await HomeWidget.getWidgetData<String>('widget_word_catalog') ?? '[]',
    );
    final progress = _decodeProgress(
      await HomeWidget.getWidgetData<String>('widget_progress_catalog') ?? '{}',
    );
    final selectedLevel =
        level ?? await HomeWidget.getWidgetData<String>('widget_level') ?? 'A1';
    final goal = dailyGoal ??
        await HomeWidget.getWidgetData<int>('widget_daily_goal') ??
        10;
    if (changed) {
      await _selectNext(words, progress, selectedLevel, goal, force: true);
    } else {
      await _selectIfNeeded(words, progress, selectedLevel, goal);
    }
    await _refreshWidgets();
  }

  /// Chooses the next card from a persisted smart ranking. This is also used
  /// by the native widget receivers so a user can advance without opening the
  /// Flutter process.
  static Future<void> nextWord() async {
    await _prepare();
    final words = _decodeWords(
      await HomeWidget.getWidgetData<String>('widget_word_catalog') ?? '[]',
    );
    final progress = _decodeProgress(
      await HomeWidget.getWidgetData<String>('widget_progress_catalog') ?? '{}',
    );
    final level =
        await HomeWidget.getWidgetData<String>('widget_level') ?? 'A1';
    final goal = await HomeWidget.getWidgetData<int>('widget_daily_goal') ?? 10;
    await _selectNext(words, progress, level, goal, force: true);
    await HomeWidget.saveWidgetData<bool>('widget_recall_revealed', false);
    await HomeWidget.saveWidgetData<bool>('widget_surprise_revealed', false);
    await _refreshWidgets();
  }

  static Future<void> refreshIfDue({
    required List<VocabularyWord> words,
    required Map<String, Map<String, dynamic>> progress,
    required String level,
    required int dailyGoal,
  }) async {
    await _prepare();
    await _writeCatalog(words, progress);
    await _selectIfNeeded(words, progress, level, dailyGoal);
    await _refreshWidgets();
  }

  static Future<void> toggleRecallAnswer() async {
    await _prepare();
    final revealed =
        await HomeWidget.getWidgetData<bool>('widget_recall_revealed') ?? false;
    await HomeWidget.saveWidgetData<bool>('widget_recall_revealed', !revealed);
    await _refreshWidgets();
  }

  /// IDs exposed by native and Flutter widget actions since local midnight.
  /// The native widget keeps this list while the Flutter process is closed;
  /// the app copies it into SQLite when it next becomes available.
  static Future<List<String>> get todayShownWordIds async {
    await _prepare();
    final now = DateTime.now();
    final today = '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    if (await HomeWidget.getWidgetData<String>('widget_shown_date') != today) {
      return const [];
    }
    return _stringList(
      await HomeWidget.getWidgetData<String>('widget_shown_today') ?? '[]',
    );
  }

  static Future<void> revealSurprise() async {
    await _prepare();
    await HomeWidget.saveWidgetData<bool>('widget_surprise_revealed', true);
    await _refreshWidgets();
  }

  static Future<void> _writeCatalog(
    List<VocabularyWord> words,
    Map<String, Map<String, dynamic>> progress,
  ) async {
    await HomeWidget.saveWidgetData<String>(
      'widget_word_catalog',
      jsonEncode(words
          .map((word) => {
                'id': word.id,
                'word': word.word,
                'meaning_tr': word.meaningTr,
                'level': word.level,
                'example_en': word.exampleEn,
                'example_tr': word.exampleTr,
                'pronunciation': word.pronunciation ?? '',
              })
          .toList()),
    );
    await HomeWidget.saveWidgetData<String>(
        'widget_progress_catalog', jsonEncode(progress));
  }

  static List<VocabularyWord> _decodeWords(String json) {
    try {
      final rows = jsonDecode(json) as List<dynamic>;
      return rows.map((row) {
        final item = row as Map<String, dynamic>;
        return VocabularyWord(
          id: item['id'] as String,
          word: item['word'] as String,
          meaningTr: item['meaning_tr'] as String,
          level: item['level'] as String,
          exampleEn: item['example_en'] as String? ?? '',
          exampleTr: item['example_tr'] as String? ?? '',
          pronunciation: item['pronunciation'] as String?,
          partOfSpeech: 'kelime',
          categoryId: '',
          categoryName: '',
          isFavorite: false,
          createdAt: DateTime.now().toUtc(),
          updatedAt: DateTime.now().toUtc(),
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  static Map<String, Map<String, dynamic>> _decodeProgress(String json) {
    try {
      final value = jsonDecode(json) as Map<String, dynamic>;
      return value.map((key, row) => MapEntry(
          key, Map<String, dynamic>.from(row as Map<dynamic, dynamic>)));
    } catch (_) {
      return {};
    }
  }

  static Future<void> _selectIfNeeded(
    List<VocabularyWord> words,
    Map<String, Map<String, dynamic>> progress,
    String level,
    int dailyGoal,
  ) async {
    final current =
        await HomeWidget.getWidgetData<String>('widget_current_word_id');
    final nextRaw =
        await HomeWidget.getWidgetData<String>('widget_next_change_at');
    final next = DateTime.tryParse(nextRaw ?? '');
    if (WidgetWordSelector.shouldKeepCurrent(
      currentId: current,
      catalogIds: words.map((word) => word.id).toSet(),
      nextChangeAt: next,
      now: DateTime.now(),
    )) {
      await _refreshSelectionOrder(
        words,
        progress,
        level,
        dailyGoal,
        current!,
      );
      return;
    }
    await _selectNext(words, progress, level, dailyGoal, force: false);
  }

  static Future<void> _refreshSelectionOrder(
    List<VocabularyWord> words,
    Map<String, Map<String, dynamic>> progress,
    String level,
    int dailyGoal,
    String currentId,
  ) async {
    final recentIds = _stringList(
      await HomeWidget.getWidgetData<String>('widget_recent_ids') ?? '[]',
    )..remove(currentId);
    final seenIds = _stringList(
      await HomeWidget.getWidgetData<String>('widget_seen_word_ids') ?? '[]',
    ).toSet();
    final mode = await DailyWordWidgetService.mode;
    final studyCount =
        await HomeWidget.getWidgetData<int>('widget_study_count') ?? 0;
    final today = _dayKey(DateTime.now());
    final newShownCount =
        await HomeWidget.getWidgetData<String>('widget_new_shown_date') == today
            ? _stringList(
                await HomeWidget.getWidgetData<String>(
                      'widget_new_shown_today',
                    ) ??
                    '[]',
              ).length
            : 0;
    final ranked = WidgetWordSelector.rank(
      words: words,
      progress: progress,
      level: level,
      mode: mode,
      studiedToday: studyCount > newShownCount ? studyCount : newShownCount,
      dailyGoal: dailyGoal,
      recentlyShownIds: recentIds,
      now: DateTime.now(),
      previouslyExposedIds: seenIds,
    );
    final order = <String>[
      currentId,
      ...ranked.map((word) => word.id).where((id) => id != currentId),
    ];
    await HomeWidget.saveWidgetData<String>(
      'widget_selection_order',
      jsonEncode(order.toSet().toList()),
    );
  }

  static Future<void> _selectNext(
    List<VocabularyWord> words,
    Map<String, Map<String, dynamic>> progress,
    String level,
    int dailyGoal, {
    required bool force,
  }) async {
    if (words.isEmpty) return;
    final now = DateTime.now();
    final mode = await DailyWordWidgetService.mode;
    final today = _dayKey(now);
    final shownDate =
        await HomeWidget.getWidgetData<String>('widget_shown_date');
    var shownToday = shownDate == today
        ? (await HomeWidget.getWidgetData<String>('widget_shown_today') ?? '[]')
        : '[]';
    var recentJson =
        await HomeWidget.getWidgetData<String>('widget_recent_ids') ?? '[]';
    final shownIds = _stringList(shownToday);
    final recentIds = _stringList(recentJson);
    final seenIds = _stringList(
      await HomeWidget.getWidgetData<String>('widget_seen_word_ids') ?? '[]',
    ).toSet();
    final studyCount =
        await HomeWidget.getWidgetData<int>('widget_study_count') ?? 0;
    final newShownCount =
        await HomeWidget.getWidgetData<String>('widget_new_shown_date') == today
            ? _stringList(
                await HomeWidget.getWidgetData<String>(
                      'widget_new_shown_today',
                    ) ??
                    '[]',
              ).length
            : 0;
    final candidates = WidgetWordSelector.rank(
      words: words,
      progress: progress,
      level: level,
      mode: mode,
      studiedToday: studyCount > newShownCount ? studyCount : newShownCount,
      dailyGoal: dailyGoal,
      recentlyShownIds: recentIds,
      now: now,
      allowNew: true,
      previouslyExposedIds: seenIds,
    );
    if (candidates.isEmpty) return;

    final currentId =
        await HomeWidget.getWidgetData<String>('widget_current_word_id');
    final chosen = force
        ? candidates.firstWhere(
            (word) => word.id != currentId,
            orElse: () => candidates.first,
          )
        : candidates.first;
    if (force && chosen.id == currentId && candidates.length > 1) {
      final index = candidates.indexWhere((word) => word.id == currentId);
      final next = index < 0 ? 0 : (index + 1) % candidates.length;
      final nextWord = candidates[next];
      await _saveSelection(
        nextWord,
        candidates,
        shownIds,
        recentIds,
        seenIds,
        progress,
        now,
      );
    } else {
      await _saveSelection(
        chosen,
        candidates,
        shownIds,
        recentIds,
        seenIds,
        progress,
        now,
      );
    }
    shownToday = jsonEncode(shownIds);
    recentJson = jsonEncode(recentIds);
    await HomeWidget.saveWidgetData<String>('widget_shown_date', today);
    await HomeWidget.saveWidgetData<String>('widget_shown_today', shownToday);
    await HomeWidget.saveWidgetData<String>('widget_recent_ids', recentJson);
  }

  static Future<void> _saveSelection(
    VocabularyWord chosen,
    List<VocabularyWord> candidates,
    List<String> shownIds,
    List<String> recentIds,
    Set<String> seenIds,
    Map<String, Map<String, dynamic>> progress,
    DateTime now,
  ) async {
    final wasSeen = seenIds.contains(chosen.id);
    final status = progress[chosen.id]?['status'] as String? ?? 'new';
    if (shownIds.isEmpty || !shownIds.contains(chosen.id)) {
      shownIds.add(chosen.id);
    }
    if (!wasSeen && status == 'new') {
      final today = _dayKey(now);
      final shownDate = await HomeWidget.getWidgetData<String>(
        'widget_new_shown_date',
      );
      final newShown = shownDate == today
          ? _stringList(
              await HomeWidget.getWidgetData<String>(
                    'widget_new_shown_today',
                  ) ??
                  '[]',
            )
          : <String>[];
      if (!newShown.contains(chosen.id)) newShown.add(chosen.id);
      await HomeWidget.saveWidgetData<String>(
        'widget_new_shown_date',
        today,
      );
      await HomeWidget.saveWidgetData<String>(
        'widget_new_shown_today',
        jsonEncode(newShown),
      );
    }
    seenIds.add(chosen.id);
    recentIds.remove(chosen.id);
    recentIds.add(chosen.id);
    if (recentIds.length > 8) recentIds.removeRange(0, recentIds.length - 8);
    await HomeWidget.saveWidgetData<String>(
        'widget_current_word_id', chosen.id);
    await HomeWidget.saveWidgetData<String>(
      'widget_seen_word_ids',
      jsonEncode(seenIds.toList()),
    );
    await HomeWidget.saveWidgetData<String>(
      'widget_selection_order',
      jsonEncode(candidates.map((word) => word.id).toList()),
    );
    await HomeWidget.saveWidgetData<String>(
        'widget_selected_at', now.toIso8601String());
    final hours = await DailyWordWidgetService.intervalHours;
    final interval = hours == 0 ? null : Duration(hours: hours);
    final mode = await DailyWordWidgetService.mode;
    final nextChange = mode == 'daily'
        ? DateTime(now.year, now.month, now.day + 1).toUtc()
        : interval == null
            ? DateTime.utc(9999)
            : now.add(interval);
    await HomeWidget.saveWidgetData<String>(
      'widget_next_change_at',
      nextChange.toIso8601String(),
    );
    await HomeWidget.saveWidgetData<bool>('widget_recall_revealed', false);
    await HomeWidget.saveWidgetData<bool>('widget_surprise_revealed', false);
  }

  static List<String> _stringList(String raw) {
    try {
      return (jsonDecode(raw) as List<dynamic>).whereType<String>().toList();
    } catch (_) {
      return [];
    }
  }

  static String _dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static Future<void> _refreshWidgets() async {
    if (Platform.isIOS) {
      await Future.wait([
        HomeWidget.updateWidget(iOSName: 'WordUpMinimalWidget'),
        HomeWidget.updateWidget(iOSName: 'WordUpContextualWidget'),
        HomeWidget.updateWidget(iOSName: 'WordUpDailyWidget'),
        HomeWidget.updateWidget(iOSName: 'WordUpRecallWidget'),
      ]);
      return;
    }
    await Future.wait(_androidProviders
        .map((name) => HomeWidget.updateWidget(qualifiedAndroidName: name)));
  }
}
