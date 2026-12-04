import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/providers.dart';
import '../../core/services/memory_game_reminder_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/premium.dart';
import '../../core/utils/sm2_algorithm.dart';
import '../../data/models/vocabulary_word.dart';
import '../../data/repositories/daily_review_repository.dart';
import '../../database/database_helper.dart';

class EveningTestScreen extends ConsumerStatefulWidget {
  const EveningTestScreen({super.key});

  @override
  ConsumerState<EveningTestScreen> createState() => _EveningTestScreenState();
}

class _EveningTestScreenState extends ConsumerState<EveningTestScreen> {
  static const _wordsPerRound = 6;
  static const _matchPalette = [
    Color(0xFF3F8F7A),
    Color(0xFF3F7FA6),
    Color(0xFFC05B52),
    Color(0xFF8C6B4F),
    Color(0xFFB0782F),
    Color(0xFFC04F7C),
    Color(0xFF287F91),
    Color(0xFF66823E),
  ];

  late final DailyReviewRepository _dailyReview;
  List<VocabularyWord> _words = const [];
  List<VocabularyWord> _meanings = const [];
  List<List<VocabularyWord>> _rounds = const [];
  int _roundIndex = 0;
  final Set<String> _matched = {};
  final Set<String> _missed = {};
  String? _selectedEnglish;
  String? _selectedTurkish;
  String? _feedback;
  bool _loading = true;
  bool _saving = false;
  int _wrongAttempts = 0;
  DateTime? _startedAt;
  DateTime? _finishedAt;
  bool _resultSaved = false;
  bool _alreadyPlayedToday = false;

  List<VocabularyWord> get _roundWords => _rounds[_roundIndex];

  Color _matchColorFor(String wordId) {
    final index = _words.indexWhere((word) => word.id == wordId);
    return _matchPalette[(index < 0 ? 0 : index) % _matchPalette.length];
  }

  @override
  void initState() {
    super.initState();
    _dailyReview = DailyReviewRepository(DatabaseHelper());
    _loadWords();
  }

  Future<void> _loadWords() async {
    try {
      final alreadyPlayed = await _dailyReview.hasPlayedMemoryGameToday();
      if (alreadyPlayed) {
        if (mounted) {
          setState(() {
            _alreadyPlayedToday = true;
            _loading = false;
          });
        }
        return;
      }
      final selected = await _dailyReview.getTodayStudyWords();
      if (selected.length < 2) selected.clear();
      selected.shuffle();
      final rounds = <List<VocabularyWord>>[];
      for (var start = 0; start < selected.length; start += _wordsPerRound) {
        rounds.add(
            selected.skip(start).take(_wordsPerRound).toList(growable: false));
      }
      final meanings = rounds.isEmpty ? <VocabularyWord>[] : [...rounds.first]
        ..shuffle();
      if (!mounted) return;
      setState(() {
        _words = selected;
        _meanings = meanings;
        _rounds = rounds;
        _loading = false;
        _startedAt = DateTime.now();
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectEnglish(VocabularyWord word) async {
    if (_saving || _matched.contains(word.id)) return;
    setState(() {
      _selectedEnglish = word.id;
      _feedback = null;
    });
    await _checkPair();
  }

  Future<void> _selectTurkish(VocabularyWord word) async {
    if (_saving || _selectedEnglish == null || _matched.contains(word.id)) {
      return;
    }
    setState(() {
      _selectedTurkish = word.id;
      _feedback = null;
    });
    await _checkPair();
  }

  Future<void> _checkPair() async {
    final englishId = _selectedEnglish;
    final turkishId = _selectedTurkish;
    if (englishId == null || turkishId == null) return;

    if (englishId == turkishId) {
      setState(() {
        _saving = true;
        _matched.add(englishId);
        _selectedEnglish = null;
        _selectedTurkish = null;
        _feedback = 'Doğru eşleşme!';
      });
      final word = _words.firstWhere((item) => item.id == englishId);
      await _saveReview(word, remembered: !_missed.contains(englishId));
      if (!mounted) return;
      final roundComplete =
          _roundWords.every((item) => _matched.contains(item.id));
      final complete = _matched.length == _words.length;
      if (complete && !_resultSaved) {
        final finishedAt = DateTime.now();
        await _dailyReview.recordMatchingGameResult(
          correctPairs: _matched.length,
          wrongAttempts: _wrongAttempts,
          durationSeconds:
              finishedAt.difference(_startedAt ?? finishedAt).inSeconds,
        );
        _resultSaved = true;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'memory_game_completed_date',
          DailyReviewRepository.dateKey(),
        );
        final reminderHour = prefs.getInt(MemoryGameReminderService.hourKey);
        final reminderMinute =
            prefs.getInt(MemoryGameReminderService.minuteKey);
        if (reminderHour != null && reminderMinute != null) {
          try {
            await MemoryGameReminderService.scheduleDaily(
              hour: reminderHour,
              minute: reminderMinute,
              completedToday: true,
            );
          } catch (_) {
            // Completing the game must not depend on notification delivery.
          }
        }
      }
      setState(() {
        _saving = false;
        if (complete) {
          _alreadyPlayedToday = true;
          _finishedAt = DateTime.now();
        } else if (roundComplete) {
          _roundIndex++;
          _meanings = [..._roundWords]..shuffle();
          _selectedEnglish = null;
          _selectedTurkish = null;
          _feedback = null;
        }
      });
      return;
    }

    setState(() {
      _wrongAttempts++;
      _missed.add(englishId);
      _feedback = 'Olmadı, tekrar dene.';
      _selectedEnglish = null;
      _selectedTurkish = null;
    });
  }

  Future<void> _saveReview(
    VocabularyWord word, {
    required bool remembered,
  }) async {
    final vocabulary = ref.read(vocabularyRepositoryProvider);
    Map<String, dynamic>? previous =
        (await vocabulary.getLocalProgress())[word.id];
    final user = ref.read(currentUserProvider);
    if (user != null) {
      try {
        final remote = await ref
            .read(wordRepositoryProvider)
            .fetchProgress(userId: user.id, wordId: word.id);
        final localAt = DateTime.tryParse(
          previous?['last_reviewed_at'] as String? ?? '',
        );
        if (remote != null &&
            remote.lastReviewedAt != null &&
            (localAt == null || remote.lastReviewedAt!.isAfter(localAt))) {
          previous = remote.toJson();
        }
      } catch (_) {
        // Continue with the local state while offline.
      }
    }

    final correctCount = previous?['correct_count'] as int? ?? 0;
    final incorrectCount = previous?['incorrect_count'] as int? ?? 0;
    final intervalDays = previous?['interval_days'] as int? ?? 0;
    final easeFactor = (previous?['ease_factor'] as num?)?.toDouble() ?? 2.5;
    final streak = previous?['review_streak'] as int? ?? correctCount;
    final now = DateTime.now().toUtc();
    final result = SM2Algorithm.calculate(
      quality: SM2Algorithm.qualityFromAnswer(
        remembered ? WordAnswer.remembered : WordAnswer.forgot,
      ),
      currentInterval: intervalDays,
      currentEaseFactor: easeFactor,
      correctCount: correctCount,
      incorrectCount: incorrectCount,
      currentStatus: previous?['status'] as String? ?? 'learning',
      currentReviewStreak: streak,
      reviewedAt: now,
    );
    await vocabulary.saveLocalProgress(
      wordId: word.id,
      status: result.status,
      correctCount: correctCount + (remembered ? 1 : 0),
      incorrectCount: incorrectCount + (remembered ? 0 : 1),
      lastReviewedAt: now,
      nextReviewAt: result.nextReviewAt,
      intervalDays: result.intervalDays,
      easeFactor: result.easeFactor,
      reviewStreak: result.reviewStreak,
    );
    await _dailyReview.recordStudyEvent(
      wordId: word.id,
      isNew: false,
      wordText: word.word,
    );

    if (user != null) {
      try {
        await ref.read(wordRepositoryProvider).upsertProgress(
              userId: user.id,
              wordId: word.id,
              status: result.status,
              correctCount: correctCount + (remembered ? 1 : 0),
              incorrectCount: incorrectCount + (remembered ? 0 : 1),
              nextReviewAt: result.nextReviewAt,
              intervalDays: result.intervalDays,
              easeFactor: result.easeFactor,
              reviewStreak: result.reviewStreak,
            );
        await ref.read(wordRepositoryProvider).recordStudyActivity(
              userId: user.id,
              wordId: word.id,
              correct: remembered,
              isNew: false,
              dailyGoal:
                  ref.read(userProfileProvider).valueOrNull?.dailyGoal ?? 10,
            );
      } catch (_) {
        // The local progress remains saved if cloud sync is unavailable.
      }
    }

    var remoteGoalCompletedDates = <String>{};
    if (user != null) {
      try {
        remoteGoalCompletedDates = await ref
            .read(wordRepositoryProvider)
            .fetchGoalCompletedStudyDateKeys(user.id);
      } catch (_) {}
    }
    await _dailyReview.syncWidgetProgress(
      dailyGoal: ref.read(userProfileProvider).valueOrNull?.dailyGoal ?? 10,
      additionalGoalCompletedDateKeys: remoteGoalCompletedDates,
    );
    ref.invalidate(todayNewWordCountProvider);
    ref.invalidate(todayStudiedWordCountProvider);
    ref.invalidate(dailyStudyStreakProvider);
    ref.invalidate(userStatsProvider);
    ref.invalidate(dueWordsProvider);
    ref.invalidate(wordGroupCountsProvider);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: context.appBackground,
        body: const SafeArea(child: SkeletonPage()),
      );
    }
    if (_alreadyPlayedToday && _finishedAt == null) {
      return _playedTodayState();
    }
    if (_words.isEmpty) return _emptyState();
    if (_finishedAt != null) return _resultScreen();

    final remaining =
        _roundWords.where((word) => !_matched.contains(word.id)).length;
    return Scaffold(
      backgroundColor: context.appBackground,
      appBar: AppBar(title: const Text('Günlük hafıza oyunu')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.appSurface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: context.appOutline),
                  boxShadow: [
                    BoxShadow(
                      color: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .primary
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.extension_rounded,
                              color: Theme.of(context).colorScheme.primary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tur ${_roundIndex + 1}/${_rounds.length} · $remaining eşleşme kaldı',
                                style: TextStyle(
                                  color: context.appOnSurface,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'İngilizce kelimeyi anlamıyla bul',
                                style: TextStyle(
                                  color: context.appOnSurfaceVariant,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .primary
                                .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${_matched.length}/${_words.length}',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 15),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _matched.length / _words.length,
                        minHeight: 7,
                        color: Theme.of(context).colorScheme.primary,
                        backgroundColor: context.appOutline,
                      ),
                    ),
                    const SizedBox(height: 9),
                    SizedBox(
                      height: 18,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: Row(
                          key: ValueKey('${_saving}_${_feedback ?? ''}'),
                          children: [
                            Icon(
                              _saving
                                  ? Icons.sync_rounded
                                  : _feedback == 'Doğru eşleşme!'
                                      ? Icons.check_circle_rounded
                                      : Icons.lightbulb_outline_rounded,
                              size: 15,
                              color: _feedback == 'Doğru eşleşme!'
                                  ? Theme.of(context).colorScheme.secondary
                                  : context.appOnSurfaceMuted,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _saving
                                  ? 'Kaydediliyor…'
                                  : (_feedback ?? 'Önce soldan bir kelime seç'),
                              style: TextStyle(
                                color: _feedback == 'Doğru eşleşme!'
                                    ? Theme.of(context).colorScheme.secondary
                                    : context.appOnSurfaceVariant,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final rowHeight =
                      ((constraints.maxHeight - 36) / _roundWords.length)
                          .clamp(58.0, 78.0)
                          .toDouble();
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _ColumnLabel(
                                  label: 'ENGLISH',
                                  icon: Icons.language_rounded),
                              Expanded(
                                child: ListView.builder(
                                  padding:
                                      const EdgeInsets.fromLTRB(0, 4, 5, 8),
                                  itemCount: _roundWords.length,
                                  itemExtent: rowHeight,
                                  itemBuilder: (context, index) {
                                    final word = _roundWords[index];
                                    return _ChoiceTile(
                                      label: word.word,
                                      selected: _selectedEnglish == word.id,
                                      matched: _matched.contains(word.id),
                                      matchColor: _matchColorFor(word.id),
                                      onTap: () => _selectEnglish(word),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _ColumnLabel(
                                  label: 'TÜRKÇE',
                                  icon: Icons.translate_rounded),
                              Expanded(
                                child: ListView.builder(
                                  padding:
                                      const EdgeInsets.fromLTRB(5, 4, 0, 8),
                                  itemCount: _meanings.length,
                                  itemExtent: rowHeight,
                                  itemBuilder: (context, index) {
                                    final word = _meanings[index];
                                    return _ChoiceTile(
                                      label: word.meaningTr,
                                      selected: _selectedTurkish == word.id,
                                      matched: _matched.contains(word.id),
                                      matchColor: _matchColorFor(word.id),
                                      onTap: _selectedEnglish == null
                                          ? null
                                          : () => _selectTurkish(word),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() => Scaffold(
        backgroundColor: context.appBackground,
        appBar: AppBar(title: const Text('Günlük hafıza oyunu')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.auto_awesome_rounded,
                  size: 54, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              Text('Bugünün oyunu için henüz yeterli kelime yok.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(
                'Bugün en az iki kelime çalışınca bu kelimelerden bir eşleştirme oyunu hazırlayacağız.',
                textAlign: TextAlign.center,
                style:
                    TextStyle(color: context.appOnSurfaceVariant, height: 1.4),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => context.go('/learn'),
                icon: const Icon(Icons.school_rounded),
                label: const Text('Kelime çalışmaya git'),
              ),
            ]),
          ),
        ),
      );

  Widget _playedTodayState() => Scaffold(
        backgroundColor: context.appBackground,
        appBar: AppBar(title: const Text('Günlük hafıza oyunu')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.task_alt_rounded,
                  size: 58, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              const Text('Bugünkü tekrarı tamamladın!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(
                'Hafıza oyunu bugün için tamamlandı. Yarın yeni öğrendiğin kelimelerle tekrar buluşacağız.',
                textAlign: TextAlign.center,
                style:
                    TextStyle(color: context.appOnSurfaceVariant, height: 1.4),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => context.go('/home'),
                icon: const Icon(Icons.home_rounded),
                label: const Text('Ana sayfaya dön'),
              ),
            ]),
          ),
        ),
      );

  Widget _resultScreen() {
    final duration = _finishedAt!.difference(_startedAt ?? _finishedAt!);
    final seconds = duration.inSeconds;
    final timeLabel = seconds >= 60
        ? '${seconds ~/ 60} dk ${seconds % 60} sn'
        : '$seconds sn';
    return Scaffold(
      backgroundColor: context.appBackground,
      appBar: AppBar(title: Text('Oyun sonucu')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.celebration_rounded,
                size: 62, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Text('Eşleştirme tamamlandı!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 22),
            _ResultMetric(label: 'Doğru eşleşme', value: '${_matched.length}'),
            _ResultMetric(label: 'Yanlış deneme', value: '$_wrongAttempts'),
            _ResultMetric(label: 'Süre', value: timeLabel),
            const SizedBox(height: 20),
            Text(
              'Kelime durumların tekrar aralıklarına göre güncellendi. Bir oyun kelimeyi tek başına tamamen öğrenilmiş yapmaz.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.appOnSurfaceVariant, height: 1.4),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => context.go('/home'),
              icon: Icon(Icons.check_rounded),
              label: Text('Tamam'),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.label,
    required this.selected,
    required this.matched,
    required this.matchColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool matched;
  final Color matchColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = matched
        ? matchColor.withValues(alpha: 0.16)
        : selected
            ? scheme.primaryContainer
            : context.appSurface;
    final foreground = matched
        ? matchColor
        : selected
            ? scheme.onPrimaryContainer
            : context.appOnSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: matched
                ? matchColor.withValues(alpha: 0.58)
                : selected
                    ? scheme.primary
                    : context.appOutline,
            width: matched || selected ? 1.6 : 1,
          ),
          boxShadow: selected || matched
              ? [
                  BoxShadow(
                    color: (matched ? matchColor : scheme.primary)
                        .withValues(alpha: 0.12),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: matched ? null : onTap,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (matched) ...[
                    Icon(Icons.check_circle_rounded,
                        size: 15, color: matchColor),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: foreground,
                        fontWeight: matched || selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ColumnLabel extends StatelessWidget {
  const _ColumnLabel({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: context.appSurfaceVariant,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: context.appOnSurfaceVariant),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: context.appOnSurfaceVariant,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
              ),
            ),
          ],
        ),
      );
}

class _ResultMetric extends StatelessWidget {
  const _ResultMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: TextStyle(color: context.appOnSurfaceVariant))),
          Text(value,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        ]),
      );
}
