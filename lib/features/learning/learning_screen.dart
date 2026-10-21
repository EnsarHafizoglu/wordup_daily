// lib/features/learning/learning_screen.dart
import 'dart:async';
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
import '../../core/services/memory_game_reminder_service.dart';
import '../../data/repositories/daily_review_repository.dart';
import '../../data/repositories/vocabulary_repository.dart';
import '../../data/models/vocabulary_word.dart';
import '../../data/models/user_word_progress.dart';
import '../../database/database_helper.dart';
import 'answer_controls.dart';
import 'study_session_plan.dart';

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
  final List<VocabularyWord> retryQueue;
  final int currentIndex;
  final bool showAnswer;
  final Map<String, WordAnswer> answers; // wordId → answer
  final Set<String> failedWordIds; // Oturumda en az bir kez bilemedim denenler
  final Set<String> retriedWordIds;
  final bool isComplete;

  const _SessionState({
    this.queue = const [],
    this.retryQueue = const [],
    this.currentIndex = 0,
    this.showAnswer = false,
    this.answers = const {},
    this.failedWordIds = const {},
    this.retriedWordIds = const {},
    this.isComplete = false,
  });

  VocabularyWord? get current => (queue.isEmpty || currentIndex >= queue.length)
      ? null
      : queue[currentIndex];

  double get progress => queue.isEmpty ? 0 : (currentIndex) / queue.length;

  int get correct =>
      answers.values.where((a) => a == WordAnswer.remembered).length;

  int get wrong => failedWordIds.length;

  _SessionState copyWith({
    List<VocabularyWord>? queue,
    List<VocabularyWord>? retryQueue,
    int? currentIndex,
    bool? showAnswer,
    Map<String, WordAnswer>? answers,
    Set<String>? failedWordIds,
    Set<String>? retriedWordIds,
    bool? isComplete,
  }) {
    return _SessionState(
      queue: queue ?? this.queue,
      retryQueue: retryQueue ?? this.retryQueue,
      currentIndex: currentIndex ?? this.currentIndex,
      showAnswer: showAnswer ?? this.showAnswer,
      answers: answers ?? this.answers,
      failedWordIds: failedWordIds ?? this.failedWordIds,
      retriedWordIds: retriedWordIds ?? this.retriedWordIds,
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
  tts.setSpeechRate(0.5);
  ref.onDispose(tts.stop);
  return tts;
});

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Ana Ekran
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class LearningScreen extends ConsumerStatefulWidget {
  const LearningScreen({
    super.key,
    this.initialWordId,
    this.startInReview = false,
  });

  final String? initialWordId;
  final bool startInReview;

  @override
  ConsumerState<LearningScreen> createState() => _LearningScreenState();
}

class _LearningScreenState extends ConsumerState<LearningScreen> {
  // null = oturum baÅŸlamadÄ±
  LearningMode? _mode;
  String _level = 'B1';
  _SessionState _session = const _SessionState();
  bool _loading = false;
  bool _initializing = true;
  bool _answerInProgress = false;
  String? _sessionDate;

  @override
  void initState() {
    super.initState();
    unawaited(_loadUserLevel());
  }

  Future<void> _loadUserLevel() async {
    try {
      // Ã–nce profil, yoksa SharedPreferences
      final profile = ref.read(userProfileProvider).valueOrNull;
      if (profile != null) {
        if (mounted) setState(() => _level = profile.level);
      } else {
        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getString('user_level');
        if (saved != null && mounted) setState(() => _level = saved);
      }
      if (!mounted) return;
      final wordId = widget.initialWordId;
      if (wordId != null && wordId.isNotEmpty) {
        final word =
            await ref.read(vocabularyRepositoryProvider).getWord(wordId);
        if (!mounted) return;
        if (word != null) {
          await _persistNewSession([word], LearningMode.mixed);
          setState(() {
            _level = word.level;
            _mode = LearningMode.mixed;
            _session = _SessionState(queue: [word]);
          });
        }
        return;
      }
      if (await _restoreSession()) return;
      if (!mounted) return;
      if (widget.startInReview) {
        await _startSession(LearningMode.review);
      }
    } finally {
      if (mounted) setState(() => _initializing = false);
    }
  }

  Future<bool> _restoreSession() async {
    try {
      final dailyReview = DailyReviewRepository(DatabaseHelper());
      final saved = await dailyReview.latestUnfinishedSession();
      if (saved == null || !mounted) return false;
      final ids = (saved['word_ids'] as List).cast<String>();
      if (ids.isEmpty) return false;
      final words = await dailyReview.getWords(ids);
      if (words.isEmpty || !mounted) return false;
      final answers = Map<String, bool>.from(saved['answers'] as Map);
      final restoredAnswers = <String, WordAnswer>{};
      for (final entry in answers.entries) {
        final word = words.where((item) =>
            item.id == entry.key ||
            item.word.trim().toLowerCase() == entry.key.toLowerCase());
        if (word.isNotEmpty) {
          restoredAnswers[word.first.id] =
              entry.value ? WordAnswer.remembered : WordAnswer.forgot;
        }
      }
      final failedWordIds = restoredAnswers.entries
          .where((entry) => entry.value == WordAnswer.forgot)
          .map((entry) => entry.key)
          .toSet();
      final seen = <String>{};
      final retriedWordIds = <String>{};
      for (final word in words) {
        if (!seen.add(word.id)) retriedWordIds.add(word.id);
      }
      final savedIndex = (saved['current_index'] as int?) ?? 0;
      final currentIndex = savedIndex.clamp(0, words.length - 1);
      final matchingModes =
          LearningMode.values.where((mode) => mode.name == saved['mode']);
      final savedMode = matchingModes.isEmpty ? null : matchingModes.first;
      setState(() {
        _sessionDate = saved['quiz_date'] as String?;
        _mode = savedMode ?? LearningMode.newWords;
        _session = _SessionState(
          queue: words,
          currentIndex: currentIndex.toInt(),
          showAnswer: saved['answer_revealed'] == true,
          answers: restoredAnswers,
          failedWordIds: failedWordIds,
          retriedWordIds: retriedWordIds,
        );
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _persistNewSession(
    List<VocabularyWord> words,
    LearningMode mode,
  ) async {
    try {
      final saved = await DailyReviewRepository(DatabaseHelper())
          .createTodaySession(words, mode: mode.name);
      _sessionDate = saved['quiz_date'] as String?;
    } catch (_) {
      _sessionDate = null;
    }
  }

  Map<String, dynamic>? _sessionSnapshot({
    required List<VocabularyWord> queue,
    required int currentIndex,
    required bool answerRevealed,
    required Map<String, WordAnswer> answers,
    required String status,
  }) {
    final quizDate = _sessionDate;
    if (quizDate == null) return null;
    return {
      'quiz_date': quizDate,
      'word_ids': queue.map(_sessionWordKey).toList(),
      'answers': {
        for (final entry in answers.entries)
          _sessionWordKey(queue.firstWhere((word) => word.id == entry.key)):
              entry.value == WordAnswer.remembered,
      },
      'current_index': currentIndex,
      'answer_revealed': answerRevealed,
      'mode': _mode?.name ?? LearningMode.newWords.name,
      'status': status,
    };
  }

  String _sessionWordKey(VocabularyWord word) => word.word.trim().toLowerCase();

  Future<void> _persistCurrentSession() async {
    final snapshot = _sessionSnapshot(
      queue: _session.queue,
      currentIndex: _session.currentIndex,
      answerRevealed: _session.showAnswer,
      answers: _session.answers,
      status: 'in_progress',
    );
    if (snapshot == null) return;
    try {
      await DailyReviewRepository(DatabaseHelper()).saveSession(snapshot);
    } catch (_) {
      // Study remains available if optional session resume storage fails.
    }
  }

  void _revealCurrentAnswer() {
    if (_session.showAnswer) return;
    setState(() => _session = _session.copyWith(showAnswer: true));
    unawaited(_persistCurrentSession());
  }

  Future<void> _startSession(
    LearningMode mode, {
    StudySessionPlan? plan,
    List<VocabularyWord>? customWords,
    int? customLimit,
  }) async {
    if (plan != null || (customWords != null && customWords.isNotEmpty)) {
      final selectedWords = plan?.words ??
          StudySessionPlan.fromWords(
            customWords!,
            requestedCount: customWords.length,
          ).words;
      if (selectedWords.isEmpty) return;
      await _persistNewSession(selectedWords, mode);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _mode = mode;
        _session = _SessionState(queue: List.from(selectedWords));
      });
      return;
    }

    setState(() {
      _loading = true;
      _mode = mode;
    });

    final repo = ref.read(vocabularyRepositoryProvider);
    repo.refreshRemoteCatalog();

    List<VocabularyWord> words;
    switch (mode) {
      case LearningMode.newWords:
        // ÖNCELİK 1: Bu seviyede daha önce takılınan / tekrar vakti gelen kelimeler!
        final candidateLists = await Future.wait([
          repo.getWords(level: _level, dueOnly: true),
          repo.getWords(level: _level, unseenOnly: true),
        ]);
        final dueWords = candidateLists[0];
        dueWords.shuffle();
        // ÖNCELİK 2: Henüz hiç çalışılmamış yeni kelimeler
        final unseenWords = candidateLists[1];
        unseenWords.shuffle();

        final dailyReview = DailyReviewRepository(DatabaseHelper());
        final studiedToday = await dailyReview.getTodayStudyWordCount();
        final dailyGoal =
            ref.read(userProfileProvider).valueOrNull?.dailyGoal ??
                (await SharedPreferences.getInstance()).getInt('daily_goal') ??
                10;
        final remainingGoal = dailyGoal - studiedToday;
        final sessionLimit =
            customLimit ?? (remainingGoal > 0 ? remainingGoal : 10);

        // Seçilen seans planı, başlangıç ekranındaki sayaçla aynı kaynaktan
        // üretilebilir; seviye dışına sessizce taşılmaz.
        final fallbackWords = await repo.getWords(level: _level);
        words = StudySessionPlan.newWords(
          dueWords: dueWords,
          unseenWords: unseenWords,
          fallbackWords: fallbackWords,
          requestedCount: sessionLimit,
        ).words;
      case LearningMode.review:
        final dueWords = await repo.getWordsForGroup('review');
        dueWords.shuffle();
        words = StudySessionPlan.fromWords(
          dueWords,
          requestedCount: customLimit ?? 15,
        ).words;
      case LearningMode.mixed:
        final candidateLists = await Future.wait([
          repo.getWords(dueOnly: true),
          repo.getWords(unseenOnly: true),
        ]);
        final due = candidateLists[0];
        final unseen = candidateLists[1];
        due.shuffle();
        unseen.shuffle();
        var combined = [...due, ...unseen];
        if (combined.isEmpty) {
          final all = await repo.getWords();
          all.shuffle();
          combined = all;
        }
        words = StudySessionPlan.fromWords(
          combined,
          requestedCount: customLimit ?? 15,
        ).words;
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

    if (words.length > 25) words = words.sublist(0, 25);

    await _persistNewSession(words, mode);
    if (!mounted) return;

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
        title: Text('Kelime Bulunamadı'),
        content: Text(
          '$_level seviyesinde çalışacak kelime bulunamadı.\nFarklı bir seviye veya mod deneyin.',
          style: TextStyle(color: context.appOnSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => _mode = null);
            },
            child: Text('Tamam'),
          ),
        ],
      ),
    );
  }

  Future<void> _onAnswer(WordAnswer answer) async {
    if (_answerInProgress) return;
    final word = _session.current;
    if (word == null) return;

    setState(() => _answerInProgress = true);
    try {
      final quality = SM2Algorithm.qualityFromAnswer(answer);
      final user = ref.read(currentUserProvider);
      final vocabularyRepo = ref.read(vocabularyRepositoryProvider);
      final localPrevious = (await vocabularyRepo.getLocalProgress())[word.id];
      UserWordProgress? previous;
      final wordRepo = user == null ? null : ref.read(wordRepositoryProvider);
      if (user != null && localPrevious == null) {
        try {
          previous =
              await wordRepo!.fetchProgress(userId: user.id, wordId: word.id);
        } catch (_) {
          // Keep learning available offline using the device's saved progress.
        }
      }
      final useLocalProgress = localPrevious != null;
      final oldCorrect = useLocalProgress
          ? localPrevious['correct_count'] as int
          : previous?.correctCount ?? 0;
      final oldIncorrect = useLocalProgress
          ? localPrevious['incorrect_count'] as int
          : previous?.incorrectCount ?? 0;
      final oldInterval = useLocalProgress
          ? localPrevious['interval_days'] as int
          : previous?.intervalDays ?? 0;
      final oldEase = useLocalProgress
          ? (localPrevious['ease_factor'] as num).toDouble()
          : previous?.easeFactor ?? 2.5;
      final oldReviewStreak = useLocalProgress
          ? (localPrevious['review_streak'] as int? ?? oldCorrect)
          : previous?.reviewStreak ?? 0;
      final oldStatus = useLocalProgress
          ? localPrevious['status'] as String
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
      final wasForgot = answer == WordAnswer.forgot;
      final newFailedWordIds = Set<String>.from(_session.failedWordIds);
      if (wasForgot) {
        newFailedWordIds.add(word.id);
      }

      final newQueue = List<VocabularyWord>.from(_session.queue);
      final nextRetryQueue = List<VocabularyWord>.from(_session.retryQueue);
      if (wasForgot &&
          !_session.retriedWordIds.contains(word.id) &&
          !nextRetryQueue.any((item) => item.id == word.id)) {
        // Yanlış cevapları mevcut turun sonuna kadar beklet.
        nextRetryQueue.add(word);
      }

      final newAnswers = Map<String, WordAnswer>.from(_session.answers);
      newAnswers.putIfAbsent(word.id, () => answer);

      final isLast = _session.currentIndex >= newQueue.length - 1;
      final shouldAskToRetry = isLast && nextRetryQueue.isNotEmpty;
      final nextIndex =
          isLast ? _session.currentIndex : _session.currentIndex + 1;
      final snapshot = _sessionSnapshot(
        queue: newQueue,
        currentIndex: nextIndex,
        answerRevealed: false,
        answers: newAnswers,
        status: isLast ? 'completed' : 'in_progress',
      );
      await dailyReview.saveStudyAnswer(
        wordId: word.id,
        status: result.status,
        correctCount: correctCount,
        incorrectCount: incorrectCount,
        lastReviewedAt: now,
        nextReviewAt: result.nextReviewAt,
        intervalDays: result.intervalDays,
        easeFactor: result.easeFactor,
        reviewStreak: result.reviewStreak,
        isNew: oldStatus == 'new',
        wordText: word.word,
        session: snapshot,
      );
      final reminderPrefs = await SharedPreferences.getInstance();
      final reminderHour =
          reminderPrefs.getInt(MemoryGameReminderService.hourKey);
      final reminderMinute =
          reminderPrefs.getInt(MemoryGameReminderService.minuteKey);
      if (reminderHour != null && reminderMinute != null) {
        try {
          await MemoryGameReminderService.scheduleDaily(
            hour: reminderHour,
            minute: reminderMinute,
            completedToday: await dailyReview.hasPlayedMemoryGameToday(),
          );
        } catch (_) {
          // Study progress is saved even if the reminder can't be updated.
        }
      }
      ref.invalidate(todayNewWordCountProvider);
      ref.invalidate(todayStudiedWordCountProvider);
      ref.invalidate(dailyStudyStreakProvider);
      ref.read(todayStudyWordsRevisionProvider.notifier).state++;
      ref.invalidate(wordGroupCountsProvider);

      setState(() {
        _session = _session.copyWith(
          retryQueue: nextRetryQueue,
          answers: newAnswers,
          failedWordIds: newFailedWordIds,
          currentIndex: nextIndex,
          showAnswer: false,
          isComplete: isLast,
        );
      });

      unawaited(_syncAnswerInBackground(
        userId: user?.id,
        wordId: word.id,
        status: result.status,
        correctCount: correctCount,
        incorrectCount: incorrectCount,
        nextReviewAt: result.nextReviewAt,
        intervalDays: result.intervalDays,
        easeFactor: result.easeFactor,
        reviewStreak: result.reviewStreak,
        correct: quality >= 3,
        isNew: oldStatus == 'new',
        dailyGoal: ref.read(userProfileProvider).valueOrNull?.dailyGoal ?? 10,
        vocabularyRepo: vocabularyRepo,
        dailyReview: dailyReview,
      ));

      if (shouldAskToRetry) {
        await _askToRetry(nextRetryQueue);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cevap kaydedilemedi. Lütfen tekrar dene.'),
          ),
        );
      }
    } finally {
      _answerInProgress = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _askToRetry(List<VocabularyWord> missedWords) async {
    final retry = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('${missedWords.length} kelimeyi bilemedin'),
        content: Text(
          'Bu kelimeleri bir tur daha tekrar edelim mi?',
          style: TextStyle(color: context.appOnSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Şimdilik bitir'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Tekrar edelim'),
          ),
        ],
      ),
    );

    if (!mounted || retry != true) return;

    setState(() {
      final queue = [..._session.queue, ...missedWords];
      _session = _session.copyWith(
        queue: queue,
        retryQueue: const [],
        retriedWordIds: {
          ..._session.retriedWordIds,
          ...missedWords.map((word) => word.id),
        },
        currentIndex: queue.length - missedWords.length,
        showAnswer: false,
        isComplete: false,
      );
    });
    await _persistCurrentSession();
  }

  Future<void> _syncAnswerInBackground({
    required String? userId,
    required String wordId,
    required String status,
    required int correctCount,
    required int incorrectCount,
    required DateTime nextReviewAt,
    required int intervalDays,
    required double easeFactor,
    required int reviewStreak,
    required bool correct,
    required bool isNew,
    required int dailyGoal,
    required VocabularyRepository vocabularyRepo,
    required DailyReviewRepository dailyReview,
  }) async {
    if (userId != null) {
      try {
        final wordRepo = ref.read(wordRepositoryProvider);
        await wordRepo.upsertProgress(
          userId: userId,
          wordId: wordId,
          status: status,
          correctCount: correctCount,
          incorrectCount: incorrectCount,
          nextReviewAt: nextReviewAt,
          intervalDays: intervalDays,
          easeFactor: easeFactor,
          reviewStreak: reviewStreak,
        );
        await wordRepo.recordStudyActivity(
          userId: userId,
          wordId: wordId,
          correct: correct,
          isNew: isNew,
          dailyGoal: dailyGoal,
        );
        ref.invalidate(userStatsProvider);
        ref.invalidate(dueWordsProvider);
        ref.invalidate(wordGroupCountsProvider);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'İlerleme bu cihazda kaydedildi; çevrimiçi eşitleme başarısız oldu.',
              ),
            ),
          );
        }
      }
    }

    try {
      await dailyReview.syncWidgetExposures();
      final allWords = await vocabularyRepo.getWords();
      final widgetProgress = await vocabularyRepo.getLocalProgress();
      await DailyWordWidgetService.refreshCatalog(
        allWords,
        progress: widgetProgress,
        level: _level,
        dailyGoal: dailyGoal,
      );

      var remoteGoalCompletedDates = <String>{};
      if (userId != null) {
        try {
          remoteGoalCompletedDates = await ref
              .read(wordRepositoryProvider)
              .fetchGoalCompletedStudyDateKeys(userId);
        } catch (_) {}
      }
      await dailyReview.syncWidgetProgress(
        dailyGoal: dailyGoal,
        additionalGoalCompletedDateKeys: remoteGoalCompletedDates,
      );
    } catch (_) {}
  }

  void _resetSession() {
    setState(() {
      _mode = null;
      _session = const _SessionState();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _initializing) {
      return Scaffold(
        backgroundColor: context.appBackground,
        body: Center(
            child: CircularProgressIndicator(
                color: Theme.of(context).colorScheme.primary)),
      );
    }

    // Oturum tamamlandı
    if (_session.isComplete) {
      return _SessionCompleteScreen(
        session: _session,
        level: _level,
        onRestart: () => _startSession(_mode ?? LearningMode.newWords),
        onRetryFailed: (failedWords) => _startSession(
          _mode ?? LearningMode.newWords,
          customWords: failedWords,
        ),
        onHome: _resetSession,
      );
    }

    // Oturum aktif
    if (_mode != null && _session.queue.isNotEmpty) {
      return _ActiveSessionScreen(
        session: _session,
        level: _level,
        mode: _mode!,
        answering: _answerInProgress,
        onShowAnswer: _revealCurrentAnswer,
        onAnswer: _onAnswer,
        onQuit: _resetSession,
      );
    }

    // Başlangıç ekranı
    return _LobbyScreen(
      level: _level,
      onStart: (mode, {plan, limit}) =>
          _startSession(mode, plan: plan, customLimit: limit),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Lobby (Mod Seçim) Ekranı
// ─────────────────────────────────────────────────────────────────────────────

final _newWordsSessionPlanProvider = FutureProvider.autoDispose
    .family<StudySessionPlan, String>((ref, level) async {
  final repo = ref.watch(vocabularyRepositoryProvider);
  final prefs = await SharedPreferences.getInstance();
  final goal = ref.watch(userProfileProvider).valueOrNull?.dailyGoal ??
      prefs.getInt('daily_goal') ??
      10;
  final wordsStudiedToday =
      await ref.watch(todayStudiedWordCountProvider.future);
  final remaining = goal - wordsStudiedToday;
  final requestedCount = remaining > 0 ? remaining : 10;
  final candidates = await Future.wait([
    repo.getWords(level: level, dueOnly: true),
    repo.getWords(level: level, unseenOnly: true),
  ]);
  final dueWords = candidates[0];
  final unseenWords = candidates[1];
  final fallbackWords = await repo.getWords(level: level);
  return StudySessionPlan.newWords(
    dueWords: dueWords,
    unseenWords: unseenWords,
    fallbackWords: fallbackWords,
    requestedCount: requestedCount,
  );
});

class _LobbyScreen extends ConsumerStatefulWidget {
  final String level;
  final void Function(
    LearningMode mode, {
    StudySessionPlan? plan,
    int? limit,
  }) onStart;

  const _LobbyScreen({
    required this.level,
    required this.onStart,
  });

  @override
  ConsumerState<_LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends ConsumerState<_LobbyScreen> {
  bool _showOtherModes = false;

  @override
  Widget build(BuildContext context) {
    final meta = _cefrMeta[widget.level];
    final scheme = Theme.of(context).colorScheme;
    final todayStudiedWordCountAsync = ref.watch(todayStudiedWordCountProvider);
    final streakAsync = ref.watch(dailyStudyStreakProvider);
    final planAsync = ref.watch(_newWordsSessionPlanProvider(widget.level));
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final dailyGoal = (profile?.dailyGoal ?? 10).clamp(1, 30);
    final todayStudiedWordCount = todayStudiedWordCountAsync.valueOrNull ?? 0;
    final plan = planAsync.valueOrNull;
    final sessionSize = plan?.wordCount ?? 0;
    final dueCount = plan?.dueWordCount ?? 0;
    final streak = streakAsync.valueOrNull;
    final goalReached = todayStudiedWordCount >= dailyGoal;
    final progress =
        (todayStudiedWordCount / dailyGoal).clamp(0.0, 1.0).toDouble();

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Öğren',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Kısa bir seansla kelimelerini pekiştir.',
                              style: TextStyle(
                                color: context.appOnSurfaceVariant,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (streak != null && streak.count > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 9),
                          decoration: BoxDecoration(
                            color: AppTheme.amber.withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.local_fire_department_rounded,
                                  color: AppTheme.amber, size: 18),
                              const SizedBox(width: 5),
                              Text('${streak.count} gün',
                                  style: TextStyle(
                                    color: context.appOnSurface,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  )),
                            ],
                          ),
                        ),
                    ],
                  ).animate().fadeIn(duration: 300.ms),
                  const SizedBox(height: 20),
                  Material(
                    color: context.appSurface,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      onTap: () => context.go('/level-selection/edit'),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: context.appOutline),
                        ),
                        child: Row(
                          children: [
                            Text(meta?.emoji ?? '📚',
                                style: const TextStyle(fontSize: 22)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Seviyen: ${widget.level} · ${meta?.label ?? ''}',
                                style: TextStyle(
                                  color: context.appOnSurface,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Icon(Icons.edit_outlined,
                                size: 17, color: scheme.primary),
                            const SizedBox(width: 4),
                            Text('Değiştir',
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                )),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [scheme.primary, context.appPrimaryDark],
                      ),
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(
                          color: scheme.primary.withValues(alpha: .22),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.auto_awesome_rounded,
                                color: scheme.onPrimary.withValues(alpha: .9),
                                size: 18),
                            const SizedBox(width: 7),
                            Text(
                              'BUGÜNKÜ ÇALIŞMAN',
                              style: TextStyle(
                                color: scheme.onPrimary.withValues(alpha: .9),
                                fontSize: 11,
                                letterSpacing: 1,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          goalReached
                              ? 'Günlük hedefini tamamladın!'
                              : 'Bugünkü seansın hazır.',
                          style: TextStyle(
                            color: scheme.onPrimary,
                            fontWeight: FontWeight.w900,
                            fontSize: 23,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          dueCount > 0
                              ? 'Önce tekrar zamanı gelen kelimeler, ardından yeniler.'
                              : 'Yeni kelimelerle başlayıp kısa tekrarlarla pekiştir.',
                          style: TextStyle(
                            color: scheme.onPrimary.withValues(alpha: .88),
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 19),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Günlük hedef',
                                style: TextStyle(
                                  color: scheme.onPrimary.withValues(alpha: .9),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                )),
                            Text('$todayStudiedWordCount / $dailyGoal kelime',
                                style: TextStyle(
                                  color: scheme.onPrimary,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                )),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 7,
                            backgroundColor:
                                scheme.onPrimary.withValues(alpha: .2),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              scheme.onPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: planAsync.isLoading ||
                                    planAsync.hasError ||
                                    sessionSize == 0
                                ? (planAsync.hasError
                                    ? () => ref.invalidate(
                                        _newWordsSessionPlanProvider(
                                            widget.level))
                                    : null)
                                : () => widget.onStart(
                                      LearningMode.newWords,
                                      plan: plan,
                                    ),
                            icon: planAsync.isLoading
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : Icon(planAsync.hasError
                                    ? Icons.refresh_rounded
                                    : Icons.play_arrow_rounded),
                            label: Text(
                              planAsync.isLoading
                                  ? 'Kelimeler hazırlanıyor…'
                                  : planAsync.hasError
                                      ? 'Tekrar dene'
                                      : sessionSize == 0
                                          ? 'Bu seviyede kelime yok'
                                          : goalReached
                                              ? 'Ek çalışma başlat · $sessionSize kelime'
                                              : 'Çalışmaya başla · $sessionSize kelime',
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: scheme.surface,
                              foregroundColor: scheme.primary,
                              minimumSize: const Size.fromHeight(52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              textStyle: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(delay: 70.ms, duration: 350.ms).slideY(
                        begin: .04,
                        end: 0,
                      ),
                  if (dueCount > 0) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 11),
                      decoration: BoxDecoration(
                        color: AppTheme.amber.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.replay_rounded,
                              color: AppTheme.amber, size: 18),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              '$dueCount kelimenin tekrar zamanı geldi. Seansın bunlarla başlayacak.',
                              style: TextStyle(
                                color: context.appOnSurface,
                                fontSize: 12,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Container(
                    decoration: BoxDecoration(
                      color: context.appSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: context.appOutline),
                    ),
                    child: Theme(
                      data: Theme.of(context).copyWith(
                        dividerColor: Colors.transparent,
                      ),
                      child: ExpansionTile(
                        initiallyExpanded: _showOtherModes,
                        onExpansionChanged: (expanded) =>
                            setState(() => _showOtherModes = expanded),
                        tilePadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 3),
                        childrenPadding:
                            const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: scheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.tune_rounded,
                              color: scheme.secondary, size: 19),
                        ),
                        title: Text(
                          'Başka bir şekilde çalış',
                          style: TextStyle(
                            color: context.appOnSurface,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          'Tekrar veya karışık seans seç',
                          style: TextStyle(
                            color: context.appOnSurfaceVariant,
                            fontSize: 11.5,
                          ),
                        ),
                        children: [
                          _AlternateStudyOption(
                            icon: Icons.replay_rounded,
                            title: 'Tekrar seansı',
                            subtitle: dueCount > 0
                                ? '$dueCount kelime tekrar bekliyor'
                                : 'Öğrendiğin kelimeleri yeniden hatırla',
                            color: AppTheme.coral,
                            onTap: () => widget.onStart(
                              LearningMode.review,
                              limit: dailyGoal,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _AlternateStudyOption(
                            icon: Icons.shuffle_rounded,
                            title: 'Karışık çalışma',
                            subtitle:
                                'Yeni ve tekrar kelimelerini birlikte çalış',
                            color: AppTheme.teal,
                            onTap: () => widget.onStart(
                              LearningMode.mixed,
                              limit: dailyGoal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Icon(Icons.touch_app_outlined,
                          color: context.appOnSurfaceVariant, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Kartı aç, anlamı hatırla; sonra “Bildim” ya da “Bilemedim” seç.',
                          style: TextStyle(
                            color: context.appOnSurfaceVariant,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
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

class _AlternateStudyOption extends StatelessWidget {
  const _AlternateStudyOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.appBackground,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                          color: context.appOnSurface,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        )),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(
                          color: context.appOnSurfaceVariant,
                          fontSize: 11,
                        )),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_rounded,
                  color: context.appOnSurfaceVariant, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

// Active learning session

class _ActiveSessionScreen extends ConsumerStatefulWidget {
  final _SessionState session;
  final String level;
  final LearningMode mode;
  final bool answering;
  final VoidCallback onShowAnswer;
  final ValueChanged<WordAnswer> onAnswer;
  final VoidCallback onQuit;

  const _ActiveSessionScreen({
    required this.session,
    required this.level,
    required this.mode,
    required this.answering,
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
  double _dragDx = 0.0;

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      duration: const Duration(milliseconds: 380),
      vsync: this,
    );
    _flipAnimation =
        Tween<double>(begin: 0, end: math.pi).animate(CurvedAnimation(
      parent: _flipController,
      curve: Curves.easeInOutCubic,
    ));
    if (widget.session.showAnswer) {
      _isFront = false;
      _flipController.value = 1;
    }
  }

  @override
  void didUpdateWidget(_ActiveSessionScreen old) {
    super.didUpdateWidget(old);
    // Yeni karta geçince kartı ve sürüklemeyi sıfırla
    if (old.session.currentIndex != widget.session.currentIndex) {
      _flipController.reset();
      _isFront = true;
      _dragDx = 0.0;
    }
    // Cevap gösterilince kart dönsün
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

  void _flipBack() {
    setState(() => _isFront = true);
    _flipController.reverse();
  }

  void _handleTap() {
    if (widget.answering) return;
    if (_isFront) {
      _flipFront();
      if (!widget.session.showAnswer) {
        widget.onShowAnswer();
      }
    } else {
      _flipBack();
    }
  }

  void _finishSwipe(WordAnswer answer) {
    setState(() => _dragDx = 0.0);
    if (widget.answering) return;
    widget.onAnswer(answer);
  }

  @override
  Widget build(BuildContext context) {
    final word = widget.session.current!;
    final color = _levelColor(word.level);
    final progress = widget.session.progress;
    final tts = ref.watch(_learningTtsProvider);
    final meta = _cefrMeta[word.level];

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                // ── Top Bar ──────────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => _showQuitDialog(context),
                        icon: Icon(Icons.close_rounded),
                        style: IconButton.styleFrom(
                          backgroundColor: context.appSurface,
                          foregroundColor: context.appOnSurfaceVariant,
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
                                  style: TextStyle(
                                    color: context.appOnSurfaceMuted,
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
                                      style: TextStyle(
                                          color: AppTheme.success,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(Icons.cancel_rounded,
                                        size: 14,
                                        color: AppTheme.error
                                            .withValues(alpha: 0.8)),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${widget.session.wrong}',
                                      style: TextStyle(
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
                                backgroundColor: context.appSurfaceVariant,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(color),
                                minHeight: 5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Kart Alanı & Swipe ─────────────────────────────────────
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final cardHeight = math
                          .min(constraints.maxHeight * 0.68, 390.0)
                          .toDouble();
                      final cardWidth =
                          math.min(constraints.maxWidth - 40, 460.0).toDouble();
                      return Center(
                        child: SizedBox(
                          height: cardHeight,
                          width: cardWidth,
                          child: GestureDetector(
                            onTap: _handleTap,
                            onHorizontalDragStart: (_) {
                              if (_dragDx != 0) setState(() => _dragDx = 0);
                            },
                            onHorizontalDragUpdate: (details) {
                              if (widget.answering) return;
                              final maxDrag = cardWidth * 0.42;
                              setState(() => _dragDx =
                                  (_dragDx + (details.primaryDelta ?? 0))
                                      .clamp(-maxDrag, maxDrag));
                            },
                            onHorizontalDragEnd: (details) {
                              if (widget.answering) return;
                              final threshold =
                                  math.max(64.0, cardWidth * 0.22);
                              final velocity = details.primaryVelocity ?? 0;
                              if (_dragDx > threshold ||
                                  (_dragDx > 24 && velocity > 700)) {
                                _finishSwipe(WordAnswer.remembered);
                              } else if (_dragDx < -threshold ||
                                  (_dragDx < -24 && velocity < -700)) {
                                _finishSwipe(WordAnswer.forgot);
                              } else {
                                setState(() => _dragDx = 0.0);
                              }
                            },
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Transform.translate(
                                  offset: Offset(_dragDx, 0),
                                  child: Transform.rotate(
                                    angle: (_dragDx / 900).clamp(-0.22, 0.22),
                                    child: AnimatedBuilder(
                                      animation: _flipAnimation,
                                      builder: (context, child) {
                                        final angle = _flipAnimation.value;
                                        final isFrontVisible =
                                            angle < math.pi / 2;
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
                                // Overlay: Sağa kaydırırken BİLDİM rozeti
                                if (_dragDx > 25)
                                  Positioned(
                                    top: 24,
                                    right: 24,
                                    child: Opacity(
                                      opacity:
                                          ((_dragDx - 25) / 50).clamp(0.0, 1.0),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 14, vertical: 7),
                                        decoration: BoxDecoration(
                                          color: AppTheme.success,
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          boxShadow: [
                                            BoxShadow(
                                              color: AppTheme.success
                                                  .withValues(alpha: 0.35),
                                              blurRadius: 10,
                                            ),
                                          ],
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.check_circle_rounded,
                                                color: Colors.white, size: 16),
                                            SizedBox(width: 5),
                                            Text('BİLDİM',
                                                style: TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w900,
                                                    fontSize: 13)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                // Overlay: Sola kaydırırken BİLEMEDİM rozeti
                                if (_dragDx < -25)
                                  Positioned(
                                    top: 24,
                                    left: 24,
                                    child: Opacity(
                                      opacity: ((-_dragDx - 25) / 50)
                                          .clamp(0.0, 1.0),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 14, vertical: 7),
                                        decoration: BoxDecoration(
                                          color: AppTheme.error,
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          boxShadow: [
                                            BoxShadow(
                                              color: AppTheme.error
                                                  .withValues(alpha: 0.35),
                                              blurRadius: 10,
                                            ),
                                          ],
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.cancel_rounded,
                                                color: Colors.white, size: 16),
                                            SizedBox(width: 5),
                                            Text('BİLEMEDİM',
                                                style: TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w900,
                                                    fontSize: 13)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // ── Alt Butonlar ──────────────────────────────────────────
                if (!widget.session.showAnswer)
                  _ShowAnswerButton(onTap: _handleTap)
                else
                  const SizedBox(height: 16),
                LearningAnswerControls(
                  enabled: !widget.answering,
                  onForgot: () => widget.onAnswer(WordAnswer.forgot),
                  onRemembered: () => widget.onAnswer(WordAnswer.remembered),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showQuitDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Oturumu Bitir?'),
        content: Text(
          'İlerleme kaydedildi. Devam etmek ister misin?',
          style: TextStyle(color: context.appOnSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Devam Et'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              widget.onQuit();
            },
            child: Text('Çık', style: TextStyle(color: AppTheme.error)),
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
        color: context.appSurface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: context.appOutline),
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
                        Text(meta?.emoji ?? '', style: TextStyle(fontSize: 13)),
                        const SizedBox(width: 5),
                        Text(
                          '${word.level} · ${meta?.label ?? ''}',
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
                    style: TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      color: context.appOnSurface,
                      letterSpacing: -1.5,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  // Telaffuz
                  if (word.pronunciation?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 8),
                    Text(
                      word.pronunciation!,
                      style: TextStyle(
                        color: context.appOnSurfaceMuted,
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
                      color: context.appSurfaceVariant,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      word.partOfSpeech,
                      style: TextStyle(
                        color: context.appOnSurfaceVariant,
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

                  Text(
                    'Dokunarak kartı çevir',
                    style: TextStyle(
                      color: context.appOnSurfaceMuted,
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
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      color: context.appOnSurface,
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
                      color: context.appSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: context.appOutline),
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
                                  size: 14, color: context.appOnSurfaceMuted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          word.exampleEn,
                          style: TextStyle(
                            fontSize: 13,
                            color: context.appOnSurface,
                            fontStyle: FontStyle.italic,
                            height: 1.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          word.exampleTr,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.appOnSurfaceVariant,
                            height: 1.4,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ).animate().fadeIn(delay: 150.ms, duration: 300.ms),

                  const SizedBox(height: 12),
                  const _CardSwipeHint(),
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
          icon: Icon(Icons.flip_rounded, size: 18),
          label: Text('Cevabı Gör'),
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

class _CardSwipeHint extends StatelessWidget {
  const _CardSwipeHint();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _CardSwipeHintSide(
            text: 'Bilemedim',
            icon: Icons.chevron_left_rounded,
            color: AppTheme.error,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _CardSwipeHintSide(
            text: 'Bildim',
            icon: Icons.chevron_right_rounded,
            color: AppTheme.success,
            reverse: true,
          ),
        ),
      ],
    );
  }
}

class _CardSwipeHintSide extends StatelessWidget {
  const _CardSwipeHintSide({
    required this.text,
    required this.icon,
    required this.color,
    this.reverse = false,
  });

  final String text;
  final IconData icon;
  final Color color;
  final bool reverse;

  @override
  Widget build(BuildContext context) {
    final label = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment:
          reverse ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: TextStyle(
            color: color.withValues(alpha: 0.76),
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            height: 1.05,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          reverse ? 'Sağa kaydır' : 'Sola kaydır',
          style: TextStyle(
            color: context.appOnSurfaceMuted,
            fontSize: 9,
            height: 1.0,
          ),
        ),
      ],
    );
    final arrow = Icon(icon, size: 18, color: color.withValues(alpha: 0.58));

    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.055),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: reverse
            ? [label, const SizedBox(width: 3), arrow]
            : [arrow, const SizedBox(width: 3), label],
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
  final ValueChanged<List<VocabularyWord>> onRetryFailed;
  final VoidCallback onHome;

  const _SessionCompleteScreen({
    required this.session,
    required this.level,
    required this.onRestart,
    required this.onRetryFailed,
    required this.onHome,
  });

  @override
  Widget build(BuildContext context) {
    // Bu oturumda en az bir kez takılınan benzersiz kelimeler
    final errorColor = Theme.of(context).colorScheme.error;
    final failedWords = session.queue
        .where((w) => session.failedWordIds.contains(w.id))
        .fold<Map<String, VocabularyWord>>({}, (map, w) {
          map[w.id] = w;
          return map;
        })
        .values
        .toList();

    final total = session.queue.map((w) => w.id).toSet().length;
    final wrong = failedWords.length;
    final correct = (total - wrong).clamp(0, total);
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
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Text(badge, style: TextStyle(fontSize: 64)).animate().scale(
                        begin: const Offset(0.3, 0.3),
                        end: const Offset(1, 1),
                        duration: 600.ms,
                        curve: Curves.elasticOut,
                      ),
                  const SizedBox(height: 16),
                  Text(
                    'Oturum Tamamlandı!',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                    textAlign: TextAlign.center,
                  ).animate().fadeIn(delay: 200.ms, duration: 400.ms),
                  const SizedBox(height: 6),
                  Text(
                    message,
                    style: TextStyle(
                      color: context.appOnSurfaceVariant,
                      fontSize: 14,
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ).animate().fadeIn(delay: 300.ms, duration: 400.ms),
                  const SizedBox(height: 24),

                  // Skor Kartları
                  Row(
                    children: [
                      _ScoreCard(
                        label: 'Toplam',
                        value: total,
                        emoji: '📚',
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      _ScoreCard(
                        label: 'İlk Seferde Doğru',
                        value: correct,
                        emoji: '✅',
                        color: AppTheme.success,
                      ),
                      const SizedBox(width: 10),
                      _ScoreCard(
                        label: 'Zorlanan',
                        value: wrong,
                        emoji: '❌',
                        color: AppTheme.error,
                      ),
                    ],
                  ).animate().fadeIn(delay: 400.ms, duration: 400.ms),
                  const SizedBox(height: 16),

                  // Başarı Yüzdesi
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border:
                          Border.all(color: badgeColor.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '$pct%',
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w900,
                            color: badgeColor,
                          ),
                        ),
                        Text(
                          'Başarı oranı',
                          style: TextStyle(
                            color: context.appOnSurfaceVariant,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: pct / 100,
                            backgroundColor: context.appSurfaceVariant,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(badgeColor),
                            minHeight: 6,
                          ),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(delay: 500.ms, duration: 400.ms),

                  // Zorlanılan Kelimeler Listesi
                  if (failedWords.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: errorColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: errorColor.withValues(alpha: 0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.refresh_rounded,
                                  color: errorColor, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                'Zorlandığın Kelimeler (${failedWords.length})',
                                style: TextStyle(
                                  color: errorColor,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Bu kelimeleri tekrar listene ekledik. İstersen hemen şimdi sadece bunları pekiştirebilirsin:',
                            style: TextStyle(
                              color: context.appOnSurfaceVariant,
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: failedWords.map((w) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: context.appSurfaceVariant,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: errorColor.withValues(alpha: 0.2)),
                                ),
                                child: Text(
                                  '${w.word} · ${w.meaningTr}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: context.appOnSurface,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => onRetryFailed(failedWords),
                              icon: Icon(Icons.bolt_rounded, size: 18),
                              label: Text(
                                  'Bilemediğim ${failedWords.length} Kelimeyi Tekrar Et'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: errorColor,
                                foregroundColor:
                                    Theme.of(context).colorScheme.onError,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(delay: 600.ms, duration: 400.ms),
                  ],

                  const SizedBox(height: 24),

                  // Butonlar
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: onRestart,
                      icon: Icon(Icons.replay_rounded, size: 18),
                      label: Text('Bu Seansı Baştan Çalış'),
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
                      icon: Icon(Icons.home_outlined, size: 18),
                      label: Text('Ana Menüye Dön'),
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
            Text(emoji, style: TextStyle(fontSize: 22)),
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
              style: TextStyle(
                color: context.appOnSurfaceVariant,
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
