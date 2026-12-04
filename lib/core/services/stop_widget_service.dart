import 'dart:convert';
import 'dart:io';

import 'package:home_widget/home_widget.dart';

import '../../data/models/learning_unit.dart';
import '../../data/models/vocabulary_word.dart';

/// Telefonun ana ekran widget'larını besler.
///
/// Widget'lar yalnızca günün durağındaki kelimeleri gösterir ve bunları
/// sırayla döndürür; başka hiçbir kelime gelmez. Döndürme, önceki/sonraki
/// ve telaffuz Android tarafında (StopWidgets.kt) uygulama kapalıyken de
/// çalışır. Burada yalnızca durağın kelimeleri ve tema yazılır.
class StopWidgetService {
  StopWidgetService._();

  static const _payloadKey = 'stop_widget_payload';
  static const _themeKey = 'stop_widget_theme';
  static const _androidProviders = [
    'com.wordupdaily.wordup_daily.widget.StopSmallWidgetProvider',
    'com.wordupdaily.wordup_daily.widget.StopMediumWidgetProvider',
    'com.wordupdaily.wordup_daily.widget.StopLargeWidgetProvider',
  ];

  static bool get _supported => Platform.isAndroid;

  /// Bugünün durağını ve (bugünkü bittiyse) yarın açılacak durağı yazar.
  /// Widget gece yarısı, uygulama açılmasa da yarının durağına geçer.
  static Future<void> publish({
    required LearningUnitStep? today,
    required List<VocabularyWord> todayWords,
    LearningUnitStep? next,
    List<VocabularyWord> nextWords = const [],
  }) async {
    if (!_supported) return;
    final payload = jsonEncode({
      'date': _dayKey(DateTime.now()),
      'today': today == null ? null : _stop(today, todayWords),
      'next': next == null ? null : _stop(next, nextWords),
    });
    final previous = await HomeWidget.getWidgetData<String>(_payloadKey);
    if (previous == payload) return;
    await HomeWidget.saveWidgetData<String>(_payloadKey, payload);
    await _refresh();
  }

  /// Oturum kapanınca ya da hesap değişince widget'lar boş duruma döner.
  static Future<void> clear() async {
    if (!_supported) return;
    if (await HomeWidget.getWidgetData<String>(_payloadKey) == null) return;
    await HomeWidget.saveWidgetData<String>(_payloadKey, null);
    await _refresh();
  }

  static Future<void> updateThemeMode(String mode) async {
    if (!_supported) return;
    final value = mode == 'dark' ? 'dark' : 'light';
    if (await HomeWidget.getWidgetData<String>(_themeKey) == value) return;
    await HomeWidget.saveWidgetData<String>(_themeKey, value);
    await _refresh();
  }

  /// Eski widget'ların bıraktığı kelime kataloğu ve ayarları siler. Katalog
  /// yüzlerce KB tutuyordu ve widget her çizildiğinde belleğe okunuyordu.
  /// Öğrenme ilerlemesi burada değil, uygulamanın veritabanında durur.
  static Future<void> removeLegacyData() async {
    if (!_supported) return;
    if (await HomeWidget.getWidgetData<String>('widget_word_catalog') == null &&
        await HomeWidget.getWidgetData<String>('widget_mode') == null) {
      return;
    }
    for (final key in _legacyKeys) {
      await HomeWidget.saveWidgetData<Object>(key, null);
    }
  }

  static const _legacyKeys = [
    'widget_word_catalog',
    'widget_progress_catalog',
    'widget_selection_order',
    'widget_seen_word_ids',
    'widget_recent_ids',
    'widget_shown_today',
    'widget_shown_date',
    'widget_new_shown_today',
    'widget_new_shown_date',
    'widget_current_word_id',
    'widget_selected_at',
    'widget_next_change_at',
    'widget_mode',
    'widget_interval_hours',
    'widget_daily_goal',
    'widget_level',
    'widget_theme_mode',
    'widget_study_count',
    'widget_study_date',
    'widget_streak_count',
    'widget_streak_last_study_date',
    'widget_recall_revealed',
    'widget_surprise_revealed',
    'widget_word_offset',
  ];

  static Map<String, dynamic>? _stop(
    LearningUnitStep step,
    List<VocabularyWord> words,
  ) {
    // Kelimeler durağın kendi sırasıyla; durağa ait olmayan hiçbir kelime
    // listeye girmez.
    final byId = {for (final word in words) word.id: word};
    final ordered = [
      for (final id in step.wordIds)
        if (byId[id] case final word? when word.word.trim().isNotEmpty) word,
    ];
    if (ordered.isEmpty) return null;
    return {
      'id': step.id,
      'title': step.displayTitle,
      'number': step.sequenceNo,
      'level': step.levelCode,
      'words': [
        for (final word in ordered)
          {
            'id': word.id,
            'word': word.word.trim(),
            'meaning': word.meaningTr.trim(),
            'pronunciation': (word.pronunciation ?? '').trim(),
            'example_en': word.exampleEn.trim(),
            'example_tr': word.exampleTr.trim(),
          },
      ],
    };
  }

  static String _dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static Future<void> _refresh() => Future.wait(_androidProviders
      .map((name) => HomeWidget.updateWidget(qualifiedAndroidName: name)));
}
