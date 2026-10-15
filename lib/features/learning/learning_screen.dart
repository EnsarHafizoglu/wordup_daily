// lib/features/learning/learning_screen.dart
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/sm2_algorithm.dart';
import '../../core/utils/english_speech.dart';
import '../../core/services/daily_word_widget_service.dart';
import '../../data/repositories/daily_review_repository.dart';
import '../../data/models/vocabulary_word.dart';
import '../../data/models/user_word_progress.dart';
import '../../database/database_helper.dart';

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Ã–ÄŸrenme Modu
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

enum LearningMode {
  newWords, // HiÃ§ gÃ¶rÃ¼lmemiÅŸ kelimeler
  review, // Favori/Ã¶ÄŸrenilen kelimeler tekrarÄ±
  mixed, // KarÄ±ÅŸÄ±k
}

const _cefrMeta = {
  'A1': (color: AppTheme.levelA1, label: 'Başlangıç', emoji: '🌱'),
  'A2': (color: AppTheme.levelA2, label: 'Temel', emoji: '🌿'),
  'B1': (color: AppTheme.levelB1, label: 'Orta', emoji: '🌳'),
  'B2': (color: AppTheme.levelB2, label: 'Orta-Üstü', emoji: '🦅'),
  'C1': (color: AppTheme.levelC1, label: 'İleri', emoji: '🚀'),
  'C2': (color: AppTheme.levelC2, label: 'Uzman', emoji: '👑'),
};

Color _levelColor(String lvl) => _cefrMeta[lvl]?.color ?? AppTheme.primary;

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Oturum Durumu
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class _SessionState {
  final List<VocabularyWord> queue;
  final int currentIndex;
  final bool showAnswer;
  final Map<String, WordAnswer> answers; // wordId â†’ answer
  final bool isComplete;

  const _SessionState({
    this.queue = const [],
    this.currentIndex = 0,
    this.showAnswer = false,
    this.answers = const {},
    this.isComplete = false,
  });

  VocabularyWord? get current => queue.isEmpty ? null : queue[currentIndex];

  double get progress => queue.isEmpty ? 0 : (currentIndex) / queue.length;

  int get correct =>
      answers.values.where((a) => a == WordAnswer.remembered).length;

  int get wrong => answers.values.where((a) => a == WordAnswer.forgot).length;

  _SessionState copyWith({
    List<VocabularyWord>? queue,
    int? currentIndex,
    bool? showAnswer,
    Map<String, WordAnswer>? answers,
    bool? isComplete,
  }) {
    return _SessionState(
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      showAnswer: showAnswer ?? this.showAnswer,
      answers: answers ?? this.answers,
      isComplete: isComplete ?? this.isComplete,
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// TTS Provider
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

final _learningTtsProvider = Provider<FlutterTts>((ref) {
  final tts = FlutterTts();
  tts.setLanguage('en-US');
  tts.setSpeechRate(0.42);
  ref.onDispose(tts.stop);
  return tts;
});

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Ana Ekran
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class LearningScreen extends ConsumerStatefulWidget {
  const LearningScreen({super.key, this.initialWordId});

  final String? initialWordId;

  @override
  ConsumerState<LearningScreen> createState() => _LearningScreenState();
}

class _LearningScreenState extends ConsumerState<LearningScreen> {
  // null = oturum baÅŸlamadÄ±
  LearningMode? _mode;
  String _level = 'B1';
  _SessionState _session = const _SessionState();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadUserLevel();
  }

  Future<void> _loadUserLevel() async {
    // Ã–nce profil, yoksa SharedPreferences
    final profile = ref.read(userProfileProvider).valueOrNull;
    if (profile != null) {
      if (mounted) setState(() => _level = profile.level);
    } else {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('user_level');
      if (saved != null && mounted) setState(() => _level = saved);
    }
    final wordId = widget.initialWordId;
    if (wordId != null && wordId.isNotEmpty) {
      final word = await ref.read(vocabularyRepositoryProvider).getWord(wordId);
      if (!mounted) return;
      if (word != null) {
        setState(() {
          _level = word.level;
          _mode = LearningMode.mixed;
          _session = _SessionState(queue: [word]);
        });
      }
    }
  }

  Future<void> _startSession(LearningMode mode) async {
    setState(() {
      _loading = true;
      _mode = mode;
    });

    final repo = ref.read(vocabularyRepositoryProvider);

    List<VocabularyWord> words;
    switch (mode) {
      case LearningMode.newWords:
        words = await repo.getWords(level: _level, unseenOnly: true);
        final dailyReview = DailyReviewRepository(DatabaseHelper());
        final studiedToday = await dailyReview.getTodayNewWordCount();
        final dailyGoal =
            ref.read(userProfileProvider).valueOrNull?.dailyGoal ??
                (await SharedPreferences.getInstance()).getInt('daily_goal') ??
                10;
        final remainingGoal = dailyGoal - studiedToday;
        final sessionLimit = remainingGoal > 0 ? remainingGoal : 15;
        words.shuffle();
        words = words.take(sessionLimit.clamp(1, 20).toInt()).toList();
      case LearningMode.review:
        words = await repo.getWords(level: _level, dueOnly: true);
        words.shuffle();
        words = words.take(15).toList();
      case LearningMode.mixed:
        final all = await repo.getWords(unseenOnly: true);
        if (all.isEmpty) {
          all.addAll(await repo.getWords(dueOnly: true));
        }
        all.shuffle();
        words = all.take(20).toList();
    }

    if (!mounted) return;

    if (words.isEmpty) {
      setState(() {
        _loading = false;
        _session = const _SessionState();
      });
      _showNoWordsDialog();
      return;
    }

    // Keep sessions focused while allowing a 20-word daily target in one run.
    if (words.length > 20) words = words.sublist(0, 20);

    setState(() {
      _loading = false;
      _session = _SessionState(queue: words);
    });
  }

  void _showNoWordsDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Kelime Bulunamadı'),
        content: Text(
          '$_level seviyesinde çalışacak kelime bulunamadı.\nFarklı bir seviye veya mod deneyin.',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => _mode = null);
            },
            child: const Text('Tamam'),
          ),
        ],
      ),
    );
  }

  Future<void> _onAnswer(WordAnswer answer) async {
    final word = _session.current;
    if (word == null) return;

    final quality = SM2Algorithm.qualityFromAnswer(answer);
    final user = ref.read(currentUserProvider);
    final vocabularyRepo = ref.read(vocabularyRepositoryProvider);
    final localPrevious = (await vocabularyRepo.getLocalProgress())[word.id];
    UserWordProgress? previous;
    final wordRepo = user == null ? null : ref.read(wordRepositoryProvider);
    if (user != null) {
      try {
        previous =
            await wordRepo!.fetchProgress(userId: user.id, wordId: word.id);
      } catch (_) {
        // Keep learning available offline using the device's saved progress.
      }
    }
    final localReviewedAt =
        DateTime.tryParse(localPrevious?['last_reviewed_at'] as String? ?? '');
    final useLocalProgress = localPrevious != null &&
        (previous == null ||
            (localReviewedAt != null &&
                (previous.lastReviewedAt == null ||
                    localReviewedAt.isAfter(previous.lastReviewedAt!))));
    final oldCorrect = useLocalProgress
        ? localPrevious!['correct_count'] as int
        : previous?.correctCount ?? 0;
    final oldIncorrect = useLocalProgress
        ? localPrevious!['incorrect_count'] as int
        : previous?.incorrectCount ?? 0;
    final oldInterval = useLocalProgress
        ? localPrevious!['interval_days'] as int
        : previous?.intervalDays ?? 0;
    final oldEase = useLocalProgress
        ? (localPrevious!['ease_factor'] as num).toDouble()
        : previous?.easeFactor ?? 2.5;
    final oldReviewStreak = useLocalProgress
        ? (localPrevious!['review_streak'] as int? ?? oldCorrect)
        : previous?.reviewStreak ?? 0;
    final oldStatus = useLocalProgress
        ? localPrevious!['status'] as String
        : previous?.status ?? 'new';
    final now = DateTime.now().toUtc();
    final result = SM2Algorithm.calculate(
      quality: quality,
      currentInterval: oldInterval,
      currentEaseFactor: oldEase,
      correctCount: oldCorrect,
      incorrectCount: oldIncorrect,
      currentStatus: oldStatus,
      currentReviewStreak: oldReviewStreak,
      reviewedAt: now,
    );
    final correctCount = oldCorrect + (quality >= 3 ? 1 : 0);
    final incorrectCount = oldIncorrect + (quality < 3 ? 1 : 0);
    final dailyReview = DailyReviewRepository(DatabaseHelper());
    await dailyReview.syncWidgetExposures();
    await dailyReview.recordStudyEvent(
      wordId: word.id,
      isNew: oldStatus == 'new',
    );
    await vocabularyRepo.saveLocalProgress(
      wordId: word.id,
      status: result.status,
      correctCount: correctCount,
      incorrectCount: incorrectCount,
      lastReviewedAt: now,
      nextReviewAt: result.nextReviewAt,
      intervalDays: result.intervalDays,
      easeFactor: result.easeFactor,
      reviewStreak: result.reviewStreak,
    );
    final allWords = await vocabularyRepo.getWords();
    final widgetProgress = await vocabularyRepo.getLocalProgress();
    if (user != null) {
      try {
        final remote = await wordRepo!.fetchProgressMap(user.id);
        for (final entry in remote.entries) {
          final localDate = DateTime.tryParse(
            widgetProgress[entry.key]?['last_reviewed_at'] as String? ?? '',
          );
          final remoteDate = DateTime.tryParse(
            entry.value['last_reviewed_at'] as String? ?? '',
          );
          if (!widgetProgress.containsKey(entry.key) ||
              (remoteDate != null &&
                  (localDate == null || remoteDate.isAfter(localDate)))) {
            widgetProgress[entry.key] = entry.value;
          }
        }
      } catch (_) {
        // The local catalog and progress are sufficient while offline.
      }
    }
    await DailyWordWidgetService.refreshCatalog(
      allWords,
      progress: widgetProgress,
      level: _level,
      dailyGoal: ref.read(userProfileProvider).valueOrNull?.dailyGoal ?? 10,
    );
    if (user != null) {
      try {
        await wordRepo!.upsertProgress(
          userId: user.id,
          wordId: word.id,
          status: result.status,
          correctCount: correctCount,
          incorrectCount: incorrectCount,
          nextReviewAt: result.nextReviewAt,
          intervalDays: result.intervalDays,
          easeFactor: result.easeFactor,
          reviewStreak: result.reviewStreak,
        );
        await wordRepo.recordStudyActivity(
            userId: user.id, correct: quality >= 3);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text(
                    'İlerleme bu cihazda kaydedildi; çevrimiçi eşitleme başarısız oldu.')),
          );
        }
      }
      ref.invalidate(userStatsProvider);
      ref.invalidate(dueWordsProvider);
    }

    var remoteStudyDates = <String>{};
    if (user != null) {
      try {
        remoteStudyDates = await wordRepo!.fetchStudyDateKeys(user.id);
      } catch (_) {}
    }
    await dailyReview.syncWidgetProgress(
      dailyGoal: ref.read(userProfileProvider).valueOrNull?.dailyGoal ?? 10,
      additionalStudyDateKeys: remoteStudyDates,
    );
    ref.invalidate(todayStudyCountProvider);
    ref.invalidate(dailyStudyStreakProvider);

    final newAnswers = Map<String, WordAnswer>.from(_session.answers)
      ..[word.id] = answer;

    final isLast = _session.currentIndex >= _session.queue.length - 1;

    setState(() {
      _session = _session.copyWith(
        answers: newAnswers,
        currentIndex:
            isLast ? _session.currentIndex : _session.currentIndex + 1,
        showAnswer: false,
        isComplete: isLast,
      );
    });
  }

  void _resetSession() {
    setState(() {
      _mode = null;
      _session = const _SessionState();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: AppTheme.bgLight,
        body: Center(child: CircularProgressIndicator(color: AppTheme.primary)),
      );
    }

    // Oturum tamamlandÄ±
    if (_session.isComplete) {
      return _SessionCompleteScreen(
        session: _session,
        level: _level,
        onRestart: () => _startSession(_mode!),
        onHome: _resetSession,
      );
    }

    // Oturum aktif
    if (_mode != null && _session.queue.isNotEmpty) {
      return _ActiveSessionScreen(
        session: _session,
        level: _level,
        mode: _mode!,
        onShowAnswer: () =>
            setState(() => _session = _session.copyWith(showAnswer: true)),
        onAnswer: _onAnswer,
        onQuit: _resetSession,
      );
    }

    // BaÅŸlangÄ±Ã§ ekranÄ±
    return _LobbyScreen(
      level: _level,
      onStart: _startSession,
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Lobby (Mod SeÃ§im) EkranÄ±
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class _LobbyScreen extends ConsumerWidget {
  final String level;
  final ValueChanged<LearningMode> onStart;

  const _LobbyScreen({
    required this.level,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meta = _cefrMeta[level];
    final color = _levelColor(level);

    return Scaffold(
      backgroundColor: AppTheme.bgLight,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // â”€â”€ BaÅŸlÄ±k â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
              Text(
                'Ö�?REN',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppTheme.primary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
              ).animate().fadeIn(duration: 400.ms),
              const SizedBox(height: 6),
              Text(
                'Bugün ne çalışmak\nistersin?',
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      height: 1.2,
                    ),
              ).animate().fadeIn(delay: 80.ms, duration: 400.ms),

              const SizedBox(height: 20),

              // â”€â”€ Aktif Seviye BandÄ± (salt okunur) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: color.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Text(meta?.emoji ?? '📚',
                        style: const TextStyle(fontSize: 22)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$level Â· ${meta?.label ?? ""}',
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Aktif seviyenle çalışıyorsun',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Profilden deÄŸiÅŸtir linki
                    GestureDetector(
                      onTap: () => context.go('/level-selection/edit'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Değiştir',
                          style: TextStyle(
                            color: color,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 120.ms, duration: 400.ms),

              const SizedBox(height: 28),

              // â”€â”€ Mod KartlarÄ± baÅŸlÄ±ÄŸÄ± â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

              // â”€â”€ Mod KartlarÄ± â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
              Text(
                'ÇALI�?MA MODU',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppTheme.textMuted,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
              ),
              const SizedBox(height: 12),

              _ModeCard(
                emoji: '✨',
                title: 'Yeni Kelimeler',
                subtitle: 'Seçtiğin seviyeden hiç görmediğin kelimeleri öğren.',
                color: color,
                index: 0,
                onTap: () => onStart(LearningMode.newWords),
              ),
              const SizedBox(height: 10),
              _ModeCard(
                emoji: '🔁',
                title: 'Tekrar',
                subtitle: 'Daha önce gördüğün kelimeleri hafızanda pekiştir.',
                color: AppTheme.accentDark,
                index: 1,
                onTap: () => onStart(LearningMode.review),
              ),
              const SizedBox(height: 10),
              _ModeCard(
                emoji: '🎲',
                title: 'Karışık',
                subtitle:
                    'Tüm seviyelerden rastgele kelimelerle süpriz çalışma.',
                color: AppTheme.levelC1,
                index: 2,
                onTap: () => onStart(LearningMode.mixed),
              ),

              const SizedBox(height: 32),

              // â”€â”€ Ä°puÃ§larÄ± â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.bgCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '💡 Nasıl çalışır?',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...[
                      '📖  Kelimeyi gör, anlamını tahmin et',
                      '🔊  Sese basarak telaffuzu dinle',
                      '✅  Cevabı aç ve ne kadar bildiğini değerlendir',
                      '🔄  SM-2 algoritması tekrar zamanını belirler',
                    ].map(
                      (tip) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          tip,
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 400.ms, duration: 500.ms),
            ],
          ),
        ),
      ),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Mod KartÄ±
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class _ModeCard extends StatelessWidget {
  final String emoji;
  final String title;
  final String subtitle;
  final Color color;
  final int index;
  final VoidCallback onTap;

  const _ModeCard({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.index,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.bgCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.30)),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.11),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.19),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(
                child: Text(emoji, style: const TextStyle(fontSize: 24)),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 16, color: color),
          ],
        ),
      )
          .animate(delay: Duration(milliseconds: 120 * index))
          .fadeIn(duration: 350.ms)
          .slideX(begin: 0.06, end: 0),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Aktif Oturum EkranÄ±
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class _ActiveSessionScreen extends ConsumerStatefulWidget {
  final _SessionState session;
  final String level;
  final LearningMode mode;
  final VoidCallback onShowAnswer;
  final ValueChanged<WordAnswer> onAnswer;
  final VoidCallback onQuit;

  const _ActiveSessionScreen({
    required this.session,
    required this.level,
    required this.mode,
    required this.onShowAnswer,
    required this.onAnswer,
    required this.onQuit,
  });

  @override
  ConsumerState<_ActiveSessionScreen> createState() =>
      _ActiveSessionScreenState();
}

class _ActiveSessionScreenState extends ConsumerState<_ActiveSessionScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _flipController;
  late Animation<double> _flipAnimation;
  bool _isFront = true;

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _flipAnimation =
        Tween<double>(begin: 0, end: math.pi).animate(CurvedAnimation(
      parent: _flipController,
      curve: Curves.easeInOutCubic,
    ));
  }

  @override
  void didUpdateWidget(_ActiveSessionScreen old) {
    super.didUpdateWidget(old);
    // Yeni karta geÃ§ince kartÄ± sÄ±fÄ±rla
    if (old.session.currentIndex != widget.session.currentIndex) {
      _flipController.reset();
      _isFront = true;
    }
    // Cevap gÃ¶sterilince kart dÃ¶nsÃ¼n
    if (!old.session.showAnswer && widget.session.showAnswer && _isFront) {
      _flipFront();
    }
  }

  @override
  void dispose() {
    _flipController.dispose();
    super.dispose();
  }

  void _flipFront() {
    setState(() => _isFront = false);
    _flipController.forward();
  }

  void _handleTap() {
    if (!widget.session.showAnswer) {
      widget.onShowAnswer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final word = widget.session.current!;
    final color = _levelColor(word.level);
    final progress = widget.session.progress;
    final tts = ref.watch(_learningTtsProvider);
    final meta = _cefrMeta[word.level];

    return Scaffold(
      backgroundColor: AppTheme.bgLight,
      body: SafeArea(
        child: Column(
          children: [
            // â”€â”€ Top Bar â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => _showQuitDialog(context),
                    icon: const Icon(Icons.close_rounded),
                    style: IconButton.styleFrom(
                      backgroundColor: AppTheme.bgCard,
                      foregroundColor: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${widget.session.currentIndex + 1} / ${widget.session.queue.length}',
                              style: const TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Row(
                              children: [
                                Icon(Icons.check_circle_rounded,
                                    size: 14,
                                    color: AppTheme.success
                                        .withValues(alpha: 0.8)),
                                const SizedBox(width: 3),
                                Text(
                                  '${widget.session.correct}',
                                  style: const TextStyle(
                                      color: AppTheme.success,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(width: 8),
                                Icon(Icons.cancel_rounded,
                                    size: 14,
                                    color:
                                        AppTheme.error.withValues(alpha: 0.8)),
                                const SizedBox(width: 3),
                                Text(
                                  '${widget.session.wrong}',
                                  style: const TextStyle(
                                      color: AppTheme.error,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: progress,
                            backgroundColor: AppTheme.bgSurface,
                            valueColor: AlwaysStoppedAnimation<Color>(color),
                            minHeight: 5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // â”€â”€ Kart AlanÄ± â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final cardHeight =
                      math.min(constraints.maxHeight * 0.72, 400.0).toDouble();
                  return Center(
                    child: SizedBox(
                      height: cardHeight,
                      width: double.infinity,
                      child: GestureDetector(
                        onTap: _handleTap,
                        child: AnimatedBuilder(
                          animation: _flipAnimation,
                          builder: (context, child) {
                            final angle = _flipAnimation.value;
                            final isFrontVisible = angle < math.pi / 2;
                            return Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()
                                ..setEntry(3, 2, 0.001)
                                ..rotateY(angle),
                              child: isFrontVisible
                                  ? _FlashcardFront(
                                      word: word,
                                      color: color,
                                      meta: meta,
                                      tts: tts,
                                    )
                                  : Transform(
                                      alignment: Alignment.center,
                                      transform: Matrix4.identity()
                                        ..rotateY(math.pi),
                                      child: _FlashcardBack(
                                        word: word,
                                        color: color,
                                        meta: meta,
                                        tts: tts,
                                      ),
                                    ),
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // â”€â”€ Alt Butonlar â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: widget.session.showAnswer
                  ? _AnswerButtons(
                      key: ValueKey(widget.session.currentIndex),
                      onAnswer: widget.onAnswer,
                    )
                  : _ShowAnswerButton(onTap: _handleTap),
            ),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _showQuitDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Oturumu Bitir?'),
        content: const Text(
          'İlerleme kaydedildi. Devam etmek ister misin?',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Devam Et'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              widget.onQuit();
            },
            child: const Text('Çık', style: TextStyle(color: AppTheme.error)),
          ),
        ],
      ),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Flashcard Ã–n YÃ¼zÃ¼
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class _FlashcardFront extends StatelessWidget {
  final VocabularyWord word;
  final Color color;
  final dynamic meta;
  final FlutterTts tts;

  const _FlashcardFront({
    required this.word,
    required this.color,
    required this.meta,
    required this.tts,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppTheme.border),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.1),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          // Top colour strip
          Container(
            height: 6,
            decoration: BoxDecoration(
              color: color,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Seviye badge
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(meta?.emoji ?? '',
                            style: const TextStyle(fontSize: 13)),
                        const SizedBox(width: 5),
                        Text(
                          '${word.level} Â· ${meta?.label ?? ''}',
                          style: TextStyle(
                            color: color,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Kelime
                  Text(
                    word.word,
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.textPrimary,
                      letterSpacing: -1.5,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  // Telaffuz
                  if (word.pronunciation?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 8),
                    Text(
                      word.pronunciation!,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 16,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  // KonuÅŸma tÃ¼rÃ¼
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.bgSurface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      word.partOfSpeech,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                  const Spacer(),

                  // TTS butonu
                  GestureDetector(
                    onTap: () => speakEnglish(tts, word.word),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 10),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: color.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.volume_up_rounded, color: color, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            'Seslendir',
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  const Text(
                    'Dokunarak kartı çevir',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Flashcard Arka YÃ¼zÃ¼
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class _FlashcardBack extends StatelessWidget {
  final VocabularyWord word;
  final Color color;
  final dynamic meta;
  final FlutterTts tts;

  const _FlashcardBack({
    required this.word,
    required this.color,
    required this.meta,
    required this.tts,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 2),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.15),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            height: 6,
            decoration: BoxDecoration(
              color: color,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Kelime (kÃ¼Ã§Ã¼k)
                  Text(
                    word.word,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // TÃ¼rkÃ§e anlam
                  Text(
                    word.meaningTr,
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.textPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ).animate().fadeIn(duration: 300.ms).scale(
                        begin: const Offset(0.85, 0.85),
                        end: const Offset(1, 1),
                      ),

                  const SizedBox(height: 16),

                  // Ã–rnek cÃ¼mle
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: AppTheme.bgCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Icon(Icons.format_quote_rounded,
                                size: 14, color: color),
                            const SizedBox(width: 4),
                            Text(
                              'Örnek',
                              style: TextStyle(
                                color: color,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            GestureDetector(
                              onTap: () => speakEnglish(tts, word.exampleEn),
                              child: Icon(Icons.volume_up_rounded,
                                  size: 14, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          word.exampleEn,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.textPrimary,
                            fontStyle: FontStyle.italic,
                            height: 1.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          word.exampleTr,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                            height: 1.4,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ).animate().fadeIn(delay: 150.ms, duration: 300.ms),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Show Answer / Answer Buttons
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class _ShowAnswerButton extends StatelessWidget {
  final VoidCallback onTap;
  const _ShowAnswerButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: onTap,
          icon: const Icon(Icons.flip_rounded, size: 18),
          label: const Text('Cevabı Gör'),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
    );
  }
}

class _AnswerButtons extends StatelessWidget {
  final ValueChanged<WordAnswer> onAnswer;
  const _AnswerButtons({super.key, required this.onAnswer});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(
        children: [
          const Text(
            'Kelimeyi bildin mi?',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _AnsBtn(
                label: 'Bilemedim',
                emoji: '😓',
                color: AppTheme.error,
                onTap: () => onAnswer(WordAnswer.forgot),
              ),
              const SizedBox(width: 8),
              _AnsBtn(
                label: 'Bildim',
                emoji: '😊',
                color: AppTheme.success,
                onTap: () => onAnswer(WordAnswer.remembered),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.15, end: 0);
  }
}

class _AnsBtn extends StatelessWidget {
  final String label;
  final String emoji;
  final Color color;
  final VoidCallback onTap;

  const _AnsBtn({
    required this.label,
    required this.emoji,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Column(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 22)),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Oturum Tamamlama EkranÄ±
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class _SessionCompleteScreen extends StatelessWidget {
  final _SessionState session;
  final String level;
  final VoidCallback onRestart;
  final VoidCallback onHome;

  const _SessionCompleteScreen({
    required this.session,
    required this.level,
    required this.onRestart,
    required this.onHome,
  });

  @override
  Widget build(BuildContext context) {
    final total = session.queue.length;
    final correct = session.correct;
    final wrong = session.wrong;
    final pct = total == 0 ? 0 : (correct / total * 100).round();

    String badge;
    String message;
    Color badgeColor;

    if (pct >= 80) {
      badge = '🏆';
      message = 'Muhteşem! Gerçekten iyi bir performans!';
      badgeColor = AppTheme.levelC2;
    } else if (pct >= 60) {
      badge = '⭐';
      message = 'Güzel iş! Düzenli çalışmayla daha da ilerlersin.';
      badgeColor = AppTheme.success;
    } else {
      badge = '💪';
      message = 'İyi bir başlangıç! Tekrar tekrar çalışmak seni güçlendirir.';
      badgeColor = AppTheme.accentDark;
    }

    return Scaffold(
      backgroundColor: AppTheme.bgLight,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              const Spacer(),

              // â”€â”€ Rozet â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
              Text(badge, style: const TextStyle(fontSize: 72)).animate().scale(
                    begin: const Offset(0.3, 0.3),
                    end: const Offset(1, 1),
                    duration: 600.ms,
                    curve: Curves.elasticOut,
                  ),

              const SizedBox(height: 24),

              Text(
                'Oturum Tamamlandı!',
                style: Theme.of(context).textTheme.headlineLarge,
                textAlign: TextAlign.center,
              ).animate().fadeIn(delay: 300.ms, duration: 400.ms),

              const SizedBox(height: 8),

              Text(
                message,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 15,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ).animate().fadeIn(delay: 450.ms, duration: 400.ms),

              const SizedBox(height: 36),

              // â”€â”€ Skor KartlarÄ± â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
              Row(
                children: [
                  _ScoreCard(
                    label: 'Toplam',
                    value: total,
                    emoji: '📚',
                    color: AppTheme.primary,
                  ),
                  const SizedBox(width: 10),
                  _ScoreCard(
                    label: 'Doğru',
                    value: correct,
                    emoji: '✅',
                    color: AppTheme.success,
                  ),
                  const SizedBox(width: 10),
                  _ScoreCard(
                    label: 'Hatalı',
                    value: wrong,
                    emoji: '❌',
                    color: AppTheme.error,
                  ),
                ],
              ).animate().fadeIn(delay: 500.ms, duration: 400.ms),

              const SizedBox(height: 16),

              // â”€â”€ BaÅŸarÄ± yÃ¼zdesi â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
                ),
                child: Column(
                  children: [
                    Text(
                      '$pct%',
                      style: TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w900,
                        color: badgeColor,
                      ),
                    ),
                    Text(
                      'Başarı oranı',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: pct / 100,
                        backgroundColor: AppTheme.bgSurface,
                        valueColor: AlwaysStoppedAnimation<Color>(badgeColor),
                        minHeight: 6,
                      ),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 600.ms, duration: 400.ms),

              const Spacer(),

              // â”€â”€ Butonlar â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: onRestart,
                  icon: const Icon(Icons.replay_rounded, size: 18),
                  label: const Text('Tekrar Çalış'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ).animate().fadeIn(delay: 700.ms, duration: 400.ms),

              const SizedBox(height: 10),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onHome,
                  icon: const Icon(Icons.home_outlined, size: 18),
                  label: const Text('Ana Menüye Dön'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ).animate().fadeIn(delay: 750.ms, duration: 400.ms),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  final String label;
  final int value;
  final String emoji;
  final Color color;

  const _ScoreCard({
    required this.label,
    required this.value,
    required this.emoji,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(height: 4),
            Text(
              '$value',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
