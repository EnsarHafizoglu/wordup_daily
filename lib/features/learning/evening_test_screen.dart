import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/providers.dart';
import '../../core/services/memory_game_reminder_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/sm2_algorithm.dart';
import '../../core/widgets/premium.dart';
import '../../data/models/vocabulary_word.dart';
import '../../data/repositories/daily_review_repository.dart';
import '../../database/database_helper.dart';

enum _PairFeedback { none, matched, wrong, selectLeftFirst }

class EveningTestScreen extends ConsumerStatefulWidget {
  const EveningTestScreen({super.key});

  @override
  ConsumerState<EveningTestScreen> createState() => _EveningTestScreenState();
}

class _EveningTestScreenState extends ConsumerState<EveningTestScreen> {
  static const _wordsPerRound = 6;
  static const _matchPalette = [
    Color(0xFF3B8A68),
    Color(0xFF3A7D86),
    Color(0xFFC9694F),
    Color(0xFF8E6C3C),
    Color(0xFFB08A3A),
    Color(0xFFA54F45),
    Color(0xFF2E7D8B),
    Color(0xFF66823E),
  ];

  static const _months = [
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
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
  String? _wrongEnglish;
  String? _wrongTurkish;
  Timer? _wrongResetTimer;
  _PairFeedback _feedback = _PairFeedback.none;
  bool _loading = true;
  bool _saving = false;
  int _wrongAttempts = 0;
  DateTime? _startedAt;
  DateTime? _finishedAt;
  bool _resultSaved = false;
  bool _alreadyPlayedToday = false;
  MemoryGameCompletionSummary? _todayCompletion;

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

  @override
  void dispose() {
    _wrongResetTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadWords() async {
    try {
      final alreadyPlayed = await _dailyReview.hasPlayedMemoryGameToday();
      if (alreadyPlayed) {
        final summary = await _dailyReview.getMemoryGameCompletionForDate();
        if (mounted) {
          setState(() {
            _alreadyPlayedToday = true;
            _todayCompletion = summary;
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

  void _clearWrongHighlight() {
    _wrongResetTimer?.cancel();
    _wrongResetTimer = null;
    _wrongEnglish = null;
    _wrongTurkish = null;
  }

  Future<void> _selectEnglish(VocabularyWord word) async {
    if (_saving || _matched.contains(word.id)) return;
    HapticFeedback.selectionClick();
    setState(() {
      _clearWrongHighlight();
      _selectedEnglish = _selectedEnglish == word.id ? null : word.id;
      _feedback = _PairFeedback.none;
    });
    await _checkPair();
  }

  Future<void> _selectTurkish(VocabularyWord word) async {
    if (_saving || _matched.contains(word.id)) return;
    if (_selectedEnglish == null) {
      HapticFeedback.selectionClick();
      setState(() {
        _feedback = _PairFeedback.selectLeftFirst;
      });
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _clearWrongHighlight();
      _selectedTurkish = word.id;
      _feedback = _PairFeedback.none;
    });
    await _checkPair();
  }

  Future<void> _checkPair() async {
    final englishId = _selectedEnglish;
    final turkishId = _selectedTurkish;
    if (englishId == null || turkishId == null) return;

    if (englishId == turkishId) {
      HapticFeedback.mediumImpact();
      setState(() {
        _saving = true;
        _matched.add(englishId);
        _selectedEnglish = null;
        _selectedTurkish = null;
        _feedback = _PairFeedback.matched;
      });
      final word = _words.firstWhere((item) => item.id == englishId);
      await _saveReview(word, remembered: !_missed.contains(englishId));
      if (!mounted) return;
      final roundComplete =
          _roundWords.every((item) => _matched.contains(item.id));
      final complete = _matched.length == _words.length;
      if (complete && !_resultSaved) {
        final finishedAt = DateTime.now();
        final durationSeconds =
            finishedAt.difference(_startedAt ?? finishedAt).inSeconds;
        await _dailyReview.recordMatchingGameResult(
          correctPairs: _matched.length,
          wrongAttempts: _wrongAttempts,
          durationSeconds: durationSeconds,
        );
        _resultSaved = true;
        _todayCompletion = MemoryGameCompletionSummary(
          correctPairs: _matched.length,
          wrongAttempts: _wrongAttempts,
          durationSeconds: durationSeconds,
        );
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
          _feedback = _PairFeedback.none;
        }
      });
      return;
    }

    HapticFeedback.lightImpact();
    _wrongResetTimer?.cancel();
    setState(() {
      _wrongAttempts++;
      _missed.add(englishId);
      _wrongEnglish = englishId;
      _wrongTurkish = turkishId;
      _feedback = _PairFeedback.wrong;
      _selectedEnglish = null;
      _selectedTurkish = null;
    });
    _wrongResetTimer = Timer(const Duration(milliseconds: 460), () {
      if (!mounted) return;
      setState(() {
        _wrongEnglish = null;
        _wrongTurkish = null;
      });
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

    ref.invalidate(todayNewWordCountProvider);
    ref.invalidate(todayStudiedWordCountProvider);
    ref.invalidate(dailyStudyStreakProvider);
    ref.invalidate(userStatsProvider);
    ref.invalidate(reviewWordsProvider);
    ref.invalidate(wordGroupCountsProvider);
  }

  void _navigateBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  String _formatDuration(int seconds) {
    if (seconds >= 60) {
      return '${seconds ~/ 60} dk ${seconds % 60} sn';
    }
    return '$seconds sn';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: context.appBackground,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: const SkeletonPage(),
            ),
          ),
        ),
      );
    }
    if (_alreadyPlayedToday && _finishedAt == null) {
      return _playedTodayState();
    }
    if (_words.isEmpty) return _emptyState();
    if (_finishedAt != null) return _resultScreen();

    final remaining =
        _roundWords.where((word) => !_matched.contains(word.id)).length;
    final progress = _words.isEmpty ? 0.0 : _matched.length / _words.length;

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: [
                _GameTopBar(
                  onBack: _navigateBack,
                  roundLabel: 'TUR ${_roundIndex + 1}/${_rounds.length}',
                  wrongCount: _wrongAttempts,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                  child: _GameHeroHeader(
                    remaining: remaining,
                    matchedCount: _matched.length,
                    totalCount: _words.length,
                    progress: progress,
                    saving: _saving,
                    hasSelectedEnglish: _selectedEnglish != null,
                    feedback: _feedback,
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final rowHeight =
                          ((constraints.maxHeight - 44) / _roundWords.length)
                              .clamp(60.0, 92.0)
                              .toDouble();
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 280),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: Row(
                            key: ValueKey(_roundIndex),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const _ColumnHeader(
                                      label: 'ENGLISH',
                                      icon: Icons.language_rounded,
                                    ),
                                    const SizedBox(height: 6),
                                    Expanded(
                                      child: ListView.builder(
                                        padding: const EdgeInsets.fromLTRB(
                                            0, 2, 6, 10),
                                        itemCount: _roundWords.length,
                                        itemExtent: rowHeight,
                                        itemBuilder: (context, index) {
                                          final word = _roundWords[index];
                                          return _ChoiceTile(
                                            label: word.word,
                                            isEnglish: true,
                                            selected:
                                                _selectedEnglish == word.id,
                                            wrong: _wrongEnglish == word.id,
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
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const _ColumnHeader(
                                      label: 'TÜRKÇE',
                                      icon: Icons.translate_rounded,
                                    ),
                                    const SizedBox(height: 6),
                                    Expanded(
                                      child: ListView.builder(
                                        padding: const EdgeInsets.fromLTRB(
                                            6, 2, 0, 10),
                                        itemCount: _meanings.length,
                                        itemExtent: rowHeight,
                                        itemBuilder: (context, index) {
                                          final word = _meanings[index];
                                          return _ChoiceTile(
                                            label: word.meaningTr,
                                            isEnglish: false,
                                            selected:
                                                _selectedTurkish == word.id,
                                            wrong: _wrongTurkish == word.id,
                                            matched: _matched.contains(word.id),
                                            matchColor: _matchColorFor(word.id),
                                            onTap: () => _selectTurkish(word),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    final isDark = context.isDarkMode;
    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                _GameTopBar(onBack: _navigateBack),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _HeroNoticeCard(
                          isDark: isDark,
                          eyebrow: 'GÜNLÜK HAFIZA OYUNU',
                          icon: Icons.auto_awesome_rounded,
                          title: 'Bugünün oyunu henüz hazır değil.',
                          description:
                              'Bugün en az iki kelime çalıştığında bu kelimelerden sana özel bir eşleştirme oyunu hazırlayacağız.',
                        ),
                        const SizedBox(height: 20),
                        GoldButton(
                          label: 'Kelime çalışmaya git',
                          icon: Icons.arrow_forward_rounded,
                          onPressed: () => context.go('/learn'),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: TextButton(
                            onPressed: _navigateBack,
                            style: TextButton.styleFrom(
                              foregroundColor: context.appOnSurfaceVariant,
                            ),
                            child: const Text('Ana sayfaya dön'),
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
      ),
    );
  }

  Widget _playedTodayState() {
    final isDark = context.isDarkMode;
    final summary = _todayCompletion;
    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                _GameTopBar(onBack: _navigateBack),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _HeroNoticeCard(
                          isDark: isDark,
                          eyebrow: 'BUGÜN TAMAMLANDI',
                          icon: Icons.task_alt_rounded,
                          iconColor: AppTheme.teal,
                          title: 'Bugünkü tekrarı tamamladın.',
                          description:
                              'Hafıza oyunu bugün için tamamlandı. Yarın yeni öğrendiğin kelimelerle tekrar buluşacağız.',
                          bottom: summary == null
                              ? null
                              : _TallyStrip(
                                  items: [
                                    (
                                      value: '${summary.correctPairs}',
                                      label: 'eşleşme'
                                    ),
                                    (
                                      value: '${summary.wrongAttempts}',
                                      label: 'hata'
                                    ),
                                    (
                                      value: _formatDuration(
                                          summary.durationSeconds),
                                      label: 'süre'
                                    ),
                                  ],
                                ),
                        ),
                        const SizedBox(height: 20),
                        GoldButton(
                          label: 'Ana sayfaya dön',
                          icon: Icons.arrow_forward_rounded,
                          onPressed: () => context.go('/home'),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TextButton(
                              onPressed: () => context.push('/history'),
                              style: TextButton.styleFrom(
                                foregroundColor: context.appOnSurfaceVariant,
                              ),
                              child: const Text('Çalışma takvimi'),
                            ),
                            Text('·',
                                style: TextStyle(
                                    color: context.appOnSurfaceVariant)),
                            TextButton(
                              onPressed: () => context.go('/learn'),
                              style: TextButton.styleFrom(
                                foregroundColor: context.appOnSurfaceVariant,
                              ),
                              child: const Text('Öğrenmeye devam et'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _resultScreen() {
    final duration = _finishedAt!.difference(_startedAt ?? _finishedAt!);
    final seconds = duration.inSeconds;
    final timeLabel = _formatDuration(seconds);
    final total = _words.length;
    final cleanMatches = (total - _missed.length).clamp(0, total);
    final pct = total == 0 ? 100 : (cleanMatches / total * 100).round();

    final String verdict;
    final String line;
    if (_wrongAttempts == 0) {
      verdict = 'Kusursuz.';
      line = 'Tüm eşleşmeleri hatasız tamamladın.';
    } else if (_wrongAttempts <= 2) {
      verdict = 'Çok iyi.';
      line = 'Kelimelerin büyük kısmını hemen hatırladın.';
    } else {
      verdict = 'Güzel iş.';
      line = 'Zorlandığın kelimeler tekrar sırasına eklendi.';
    }

    final now = DateTime.now();
    final date = '${now.day} ${_months[now.month - 1]}';
    final ink = context.appOnSurface;
    final soft = context.appOnSurfaceVariant;
    final gold = context.heroAccent;
    final rule = AppTheme.accent.withValues(alpha: .35);

    Widget fade(Widget child, int delayMs) => child
        .animate()
        .fadeIn(delay: delayMs.ms, duration: 420.ms, curve: Curves.easeOut)
        .slideY(begin: .06, end: 0, curve: Curves.easeOutCubic);

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(28, 18, 28, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(children: [
                            Text('HAFIZA OYUNU',
                                style: AppTheme.font(
                                    color: gold,
                                    fontSize: 10.5,
                                    letterSpacing: 2,
                                    fontWeight: FontWeight.w800)),
                            const SizedBox(width: 10),
                            Expanded(child: Container(height: 1, color: rule)),
                            const SizedBox(width: 10),
                            Text(date,
                                style: AppTheme.font(
                                    color: soft,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600)),
                          ]),
                          const Spacer(flex: 3),
                          fade(
                            Text(verdict,
                                style: AppTheme.display(
                                    color: ink,
                                    fontSize: 40,
                                    height: 1.05,
                                    letterSpacing: -.6)),
                            0,
                          ),
                          const SizedBox(height: 10),
                          fade(
                            Text(line,
                                style: TextStyle(
                                    color: soft, fontSize: 15, height: 1.45)),
                            90,
                          ),
                          const Spacer(flex: 2),
                          fade(
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                TweenAnimationBuilder<double>(
                                  tween: Tween(
                                      begin: 0, end: _matched.length * 1.0),
                                  duration: const Duration(milliseconds: 900),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, v, _) => Text(
                                    '${v.round()}',
                                    style: AppTheme.display(
                                        color: ink,
                                        fontSize: 88,
                                        height: .9,
                                        fontWeight: FontWeight.w600),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(
                                      left: 6, bottom: 10),
                                  child: Text('/ $total',
                                      style: AppTheme.display(
                                          color: soft,
                                          fontSize: 28,
                                          fontWeight: FontWeight.w500)),
                                ),
                                const Spacer(),
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text('%$pct',
                                          style: AppTheme.font(
                                              color: gold,
                                              fontSize: 18,
                                              fontWeight: FontWeight.w800)),
                                      Text('ilk denemede',
                                          style: TextStyle(
                                              color: soft, fontSize: 11.5)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            180,
                          ),
                          const SizedBox(height: 14),
                          fade(
                            ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: pct / 100),
                                duration: const Duration(milliseconds: 900),
                                curve: Curves.easeOutCubic,
                                builder: (context, v, _) =>
                                    LinearProgressIndicator(
                                  value: v,
                                  minHeight: 3,
                                  backgroundColor: context.heroTrack,
                                  valueColor:
                                      AlwaysStoppedAnimation<Color>(
                                          AppTheme.progress(
                                              context.isDarkMode)),
                                ),
                              ),
                            ),
                            220,
                          ),
                          const Spacer(flex: 2),
                          fade(
                            _TallyStrip(
                              items: [
                                (
                                  value: '${_matched.length}',
                                  label: 'doğru eşleşme'
                                ),
                                (value: '$_wrongAttempts', label: 'yanlış'),
                                (value: timeLabel, label: 'süre'),
                              ],
                            ),
                            280,
                          ),
                          const SizedBox(height: 14),
                          fade(
                            Text(
                              'Kelime durumların tekrar aralıklarına göre güncellendi.',
                              style: AppTheme.display(
                                      color: soft,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: 0)
                                  .copyWith(fontStyle: FontStyle.italic),
                            ),
                            340,
                          ),
                          const Spacer(flex: 3),
                          fade(
                            GoldButton(
                              label: 'Ana sayfaya dön',
                              icon: Icons.arrow_forward_rounded,
                              onPressed: () => context.go('/home'),
                            ),
                            400,
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              TextButton(
                                onPressed: () => context.push('/history'),
                                style:
                                    TextButton.styleFrom(foregroundColor: soft),
                                child: const Text('Takvimi gör'),
                              ),
                              Text('·', style: TextStyle(color: soft)),
                              TextButton(
                                onPressed: () =>
                                    context.go('/words?group=review'),
                                style:
                                    TextButton.styleFrom(foregroundColor: soft),
                                child: const Text('Tekrarlara bak'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GameTopBar extends StatelessWidget {
  const _GameTopBar({
    required this.onBack,
    this.roundLabel,
    this.wrongCount,
  });

  final VoidCallback onBack;
  final String? roundLabel;
  final int? wrongCount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 18, 6),
      child: Row(
        children: [
          IconButton.filledTonal(
            tooltip: 'Geri',
            onPressed: onBack,
            style: IconButton.styleFrom(
              backgroundColor: context.appSurface,
              foregroundColor: context.appOnSurface,
              side: BorderSide(color: context.appOutline),
            ),
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const GoldEyebrow('GÜNLÜK PRATİK'),
                const SizedBox(height: 2),
                Text(
                  'Hafıza oyunu',
                  style: AppTheme.display(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: context.appOnSurface,
                  ),
                ),
              ],
            ),
          ),
          if (wrongCount != null && wrongCount! > 0) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: context.isDarkMode
                    ? AppTheme.coral.withValues(alpha: .16)
                    : AppTheme.coralLight,
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: AppTheme.coral.withValues(alpha: .35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.close_rounded,
                      size: 13, color: AppTheme.coral),
                  const SizedBox(width: 4),
                  Text(
                    '$wrongCount',
                    style: AppTheme.font(
                      color: AppTheme.coral,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (roundLabel != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: context.appSurface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppTheme.accent.withValues(alpha: .5),
                ),
              ),
              child: Text(
                roundLabel!,
                style: AppTheme.font(
                  color: context.heroAccent,
                  fontSize: 11,
                  letterSpacing: .6,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GameHeroHeader extends StatelessWidget {
  const _GameHeroHeader({
    required this.remaining,
    required this.matchedCount,
    required this.totalCount,
    required this.progress,
    required this.saving,
    required this.hasSelectedEnglish,
    required this.feedback,
  });

  final int remaining;
  final int matchedCount;
  final int totalCount;
  final double progress;
  final bool saving;
  final bool hasSelectedEnglish;
  final _PairFeedback feedback;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final accent = context.heroAccent;
    final (statusIcon, statusText, statusColor) = switch (feedback) {
      _PairFeedback.matched => (
          Icons.check_circle_rounded,
          'Doğru eşleşme!',
          AppTheme.teal,
        ),
      _PairFeedback.wrong => (
          Icons.error_outline_rounded,
          'Olmadı, tekrar dene.',
          AppTheme.coral,
        ),
      _PairFeedback.selectLeftFirst => (
          Icons.touch_app_rounded,
          'Önce soldan bir İngilizce kelime seç.',
          accent,
        ),
      _PairFeedback.none => saving
          ? (
              Icons.sync_rounded,
              'Kaydediliyor…',
              context.heroFgSoft,
            )
          : hasSelectedEnglish
              ? (
                  Icons.arrow_forward_rounded,
                  'Şimdi sağdan Türkçe anlamını seç',
                  accent,
                )
              : (
                  Icons.lightbulb_outline_rounded,
                  'Soldan bir İngilizce kelime seç',
                  context.heroFgSoft,
                ),
    };

    return Container(
      decoration: context.heroDecoration(radius: 24),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -40,
            top: -48,
            child: IgnorePointer(
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.accent.withValues(alpha: isDark ? .12 : .2),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: -12,
            top: -20,
            child: IgnorePointer(
              child: Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.accent.withValues(alpha: isDark ? .08 : .14),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 15, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            remaining == 1
                                ? 'Son 1 eşleşme kaldı'
                                : '$remaining eşleşme kaldı',
                            style: AppTheme.display(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: context.heroFg,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'İngilizce kelimeyi anlamıyla buluştur',
                            style: TextStyle(
                              color: context.heroFgSoft,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: context.appSurface.withValues(alpha: .72),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppTheme.accent.withValues(alpha: .38),
                        ),
                      ),
                      child: Text(
                        '$matchedCount / $totalCount',
                        style: AppTheme.font(
                          color: accent,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    backgroundColor: context.heroTrack,
                    valueColor: AlwaysStoppedAnimation<Color>(
                        AppTheme.progress(context.isDarkMode)),
                  ),
                ),
                const SizedBox(height: 10),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Row(
                    key: ValueKey(
                        '${saving}_${hasSelectedEnglish}_${feedback.name}'),
                    children: [
                      Icon(statusIcon, size: 15, color: statusColor),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          statusText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.font(
                            color: statusColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroNoticeCard extends StatelessWidget {
  const _HeroNoticeCard({
    required this.isDark,
    required this.eyebrow,
    required this.icon,
    required this.title,
    required this.description,
    this.iconColor,
    this.bottom,
  });

  final bool isDark;
  final String eyebrow;
  final IconData icon;
  final Color? iconColor;
  final String title;
  final String description;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final accent = iconColor ?? context.heroAccent;
    return Container(
      decoration: context.heroDecoration(radius: 28),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -46,
            top: -54,
            child: IgnorePointer(
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color:
                        AppTheme.accent.withValues(alpha: isDark ? .14 : .22),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: -14,
            top: -22,
            child: IgnorePointer(
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color:
                        AppTheme.accent.withValues(alpha: isDark ? .10 : .16),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GoldEyebrow(eyebrow),
                const SizedBox(height: 18),
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: accent.withValues(alpha: .3)),
                  ),
                  child: Icon(icon, color: accent, size: 26),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: AppTheme.display(
                    fontSize: 28,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    color: context.heroFg,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  description,
                  style: TextStyle(
                    color: context.heroFgSoft,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                if (bottom != null) ...[
                  const SizedBox(height: 20),
                  bottom!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TallyStrip extends StatelessWidget {
  const _TallyStrip({required this.items});

  final List<({String value, String label})> items;

  @override
  Widget build(BuildContext context) {
    final rule = AppTheme.accent.withValues(alpha: .35);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: Border.symmetric(horizontal: BorderSide(color: rule)),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) VerticalDivider(width: 1, thickness: 1, color: rule),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      items[i].value,
                      style: AppTheme.display(
                        color: context.appOnSurface,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      items[i].label,
                      style: TextStyle(
                        color: context.appOnSurfaceVariant,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ColumnHeader extends StatelessWidget {
  const _ColumnHeader({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: context.appSurfaceVariant,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: context.appOutline.withValues(alpha: .7),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: context.heroAccent),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTheme.font(
              color: context.appOnSurfaceVariant,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.label,
    required this.isEnglish,
    required this.selected,
    required this.wrong,
    required this.matched,
    required this.matchColor,
    required this.onTap,
  });

  final String label;
  final bool isEnglish;
  final bool selected;
  final bool wrong;
  final bool matched;
  final Color matchColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final background = wrong
        ? (isDark
            ? AppTheme.coral.withValues(alpha: .2)
            : AppTheme.coralLight)
        : matched
            ? matchColor.withValues(alpha: isDark ? .18 : .12)
            : selected
                ? (isDark ? const Color(0xFF2E2716) : AppTheme.accentLight)
                : context.appSurface;

    final borderColor = wrong
        ? AppTheme.coral
        : matched
            ? matchColor.withValues(alpha: .6)
            : selected
                ? AppTheme.accent
                : context.appOutline.withValues(alpha: isDark ? .9 : .75);

    final foreground = wrong
        ? AppTheme.coral
        : matched
            ? matchColor
            : selected
                ? (isDark ? AppTheme.primaryOnDark : AppTheme.onGold)
                : context.appOnSurface;

    final shadows = selected
        ? [
            BoxShadow(
              color: AppTheme.accent.withValues(alpha: isDark ? .24 : .2),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ]
        : wrong
            ? [
                BoxShadow(
                  color: AppTheme.coral.withValues(alpha: .2),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : matched
                ? const <BoxShadow>[]
                : context.appCardShadow;

    final card = AnimatedScale(
      scale: selected ? 1.02 : 1.0,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: borderColor,
            width: selected || wrong || matched ? 1.6 : 1,
          ),
          boxShadow: shadows,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            onTap: matched ? null : onTap,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (matched) ...[
                    Icon(Icons.check_circle_rounded,
                        size: 16, color: matchColor),
                    const SizedBox(width: 6),
                  ] else if (selected) ...[
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: AppTheme.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: AppTheme.font(
                        color: foreground,
                        fontWeight: selected || matched || isEnglish
                            ? FontWeight.w700
                            : FontWeight.w600,
                        fontSize: isEnglish ? 14.5 : 13.5,
                        height: 1.2,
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

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: TweenAnimationBuilder<double>(
        key: ValueKey('shake_$wrong'),
        tween: Tween(begin: 0, end: wrong ? 1 : 0),
        duration: const Duration(milliseconds: 360),
        builder: (context, t, child) {
          final dx = wrong ? math.sin(t * math.pi * 4) * 5 * (1 - t) : 0.0;
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
        child: card,
      ),
    );
  }
}
