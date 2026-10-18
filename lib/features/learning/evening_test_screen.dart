import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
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
  static const _pairLimit = 8;

  late final DailyReviewRepository _dailyReview;
  List<VocabularyWord> _words = const [];
  List<VocabularyWord> _meanings = const [];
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

  @override
  void initState() {
    super.initState();
    _dailyReview = DailyReviewRepository(DatabaseHelper());
    _loadWords();
  }

  Future<void> _loadWords() async {
    try {
      final vocabulary = ref.read(vocabularyRepositoryProvider);
      final words = await vocabulary.getWords();
      final progress = await vocabulary.getLocalProgress();
      final user = ref.read(currentUserProvider);
      if (user != null) {
        try {
          final remote =
              await ref.read(wordRepositoryProvider).fetchProgressMap(user.id);
          for (final entry in remote.entries) {
            final localAt = DateTime.tryParse(
              progress[entry.key]?['last_reviewed_at'] as String? ?? '',
            );
            final remoteAt = DateTime.tryParse(
              entry.value['last_reviewed_at'] as String? ?? '',
            );
            if (!progress.containsKey(entry.key) ||
                (remoteAt != null &&
                    (localAt == null || remoteAt.isAfter(localAt)))) {
              progress[entry.key] = entry.value;
            }
          }
        } catch (_) {
          // Offline use continues with the device's saved progress.
        }
      }

      final now = DateTime.now().toUtc();
      final candidates = words.where((word) {
        final row = progress[word.id];
        return row != null && (row['status'] as String? ?? 'new') != 'new';
      }).toList();
      candidates.sort((a, b) {
        final aRow = progress[a.id]!;
        final bRow = progress[b.id]!;
        final aStatus = aRow['status'] as String? ?? 'new';
        final bStatus = bRow['status'] as String? ?? 'new';
        final aDue = DateTime.tryParse(
              aRow['next_review_at'] as String? ?? '',
            )?.toUtc() ??
            DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
        final bDue = DateTime.tryParse(
              bRow['next_review_at'] as String? ?? '',
            )?.toUtc() ??
            DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
        int priority(String status, DateTime dueAt) {
          if (status == 'review') return 0;
          if (!dueAt.isAfter(now)) return 1;
          if (status == 'learning') return 2;
          return 3;
        }

        final byPriority = priority(aStatus, aDue) - priority(bStatus, bDue);
        if (byPriority != 0) return byPriority;
        return aDue.compareTo(bDue);
      });
      final selected = candidates.take(_pairLimit).toList();
      selected.shuffle();
      final meanings = [...selected]..shuffle();
      if (!mounted) return;
      setState(() {
        _words = selected;
        _meanings = meanings;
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
      }
      setState(() {
        _saving = false;
        if (complete) _finishedAt = DateTime.now();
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
    await _dailyReview.recordStudyEvent(wordId: word.id, isNew: false);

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
    ref.invalidate(todayStudyCountProvider);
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
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_words.isEmpty) return _emptyState();
    if (_finishedAt != null) return _resultScreen();

    final remaining = _words.length - _matched.length;
    return Scaffold(
      backgroundColor: context.appBackground,
      appBar: AppBar(title: Text('Pekiştirme')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$remaining eşleşme kaldı',
                      style: TextStyle(
                          color: context.appOnSurfaceVariant, fontSize: 14)),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: _matched.length / _words.length,
                      minHeight: 7,
                      color: Theme.of(context).colorScheme.primary,
                      backgroundColor: context.appOutline,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'İngilizce kelimeyi, ardından doğru Türkçe anlamını seç.',
                    style: TextStyle(color: context.appOnSurfaceVariant),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 24,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      child: Text(
                        _saving ? 'Kaydediliyor…' : (_feedback ?? ' '),
                        key: ValueKey('${_saving}_${_feedback ?? ''}'),
                        style: TextStyle(
                          color: _feedback == 'Doğru eşleşme!'
                              ? Theme.of(context).colorScheme.secondary
                              : Theme.of(context).colorScheme.error,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final rowHeight =
                      (constraints.maxHeight - 8) / _words.length.clamp(1, 8);
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 6, 12),
                          itemCount: _words.length,
                          itemExtent: rowHeight,
                          itemBuilder: (context, index) {
                            final word = _words[index];
                            return _ChoiceTile(
                              label: word.word,
                              selected: _selectedEnglish == word.id,
                              matched: _matched.contains(word.id),
                              onTap: () => _selectEnglish(word),
                            );
                          },
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(6, 4, 16, 12),
                          itemCount: _meanings.length,
                          itemExtent: rowHeight,
                          itemBuilder: (context, index) {
                            final word = _meanings[index];
                            return _ChoiceTile(
                              label: word.meaningTr,
                              selected: _selectedTurkish == word.id,
                              matched: _matched.contains(word.id),
                              onTap: _selectedEnglish == null
                                  ? null
                                  : () => _selectTurkish(word),
                            );
                          },
                        ),
                      ),
                    ],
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
        appBar: AppBar(title: Text('Pekiştirme')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.auto_awesome_rounded,
                  size: 54, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              Text('Pekiştirilecek kelime henüz yok.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(
                'Önce birkaç kelime çalış. Öğrendiğin kelimeler burada eşleştirme oyununa eklenecek.',
                textAlign: TextAlign.center,
                style:
                    TextStyle(color: context.appOnSurfaceVariant, height: 1.4),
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
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool matched;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = matched
        ? scheme.secondaryContainer
        : selected
            ? scheme.primaryContainer
            : context.appSurface;
    final foreground = matched
        ? scheme.onSecondaryContainer
        : selected
            ? scheme.onPrimaryContainer
            : context.appOnSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: matched ? null : onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: matched
                    ? scheme.secondary.withValues(alpha: 0.5)
                    : selected
                        ? scheme.primary
                        : context.appOutline,
                width: selected ? 1.8 : 1,
              ),
            ),
            child: AnimatedOpacity(
              opacity: matched ? 0.62 : 1,
              duration: const Duration(milliseconds: 180),
              child: Text(
                label,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
