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
import '../../data/models/learning_content_type.dart';
import '../../data/models/user_word_progress.dart';
import '../../database/database_helper.dart';
import 'answer_controls.dart';
import 'learning_path_screen.dart';
import 'study_session_plan.dart';

part 'learning_lobby.dart';
part 'learning_active_session.dart';
part 'learning_flashcard.dart';
part 'learning_session_complete.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Öğrenme Modu
// ─────────────────────────────────────────────────────────────────────────────

enum LearningMode {
  newWords, // Hiç görülmemiş kelimeler
  review, // Favori/öğrenilen kelimeler tekrarı
  mixed, // Karışık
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

// ─────────────────────────────────────────────────────────────────────────────
// Oturum Durumu
// ─────────────────────────────────────────────────────────────────────────────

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

// ─────────────────────────────────────────────────────────────────────────────
// TTS Provider
// ─────────────────────────────────────────────────────────────────────────────

Timer? _widgetRefreshTimer;

/// Arka arkaya gelen cevaplarda widget güncellemesini tek seferde toplar.
void _scheduleWidgetRefresh(Future<void> Function() refresh) {
  _widgetRefreshTimer?.cancel();
  _widgetRefreshTimer = Timer(const Duration(seconds: 3), () {
    unawaited(refresh().catchError((_) {}));
  });
}

/// Hafıza oyunu hatırlatıcısındaki günlük kelime sayısını günceller.
Future<void> _refreshMemoryGameReminder(
    DailyReviewRepository dailyReview) async {
  final prefs = await SharedPreferences.getInstance();
  final hour = prefs.getInt(MemoryGameReminderService.hourKey);
  final minute = prefs.getInt(MemoryGameReminderService.minuteKey);
  if (hour == null || minute == null) return;
  try {
    await MemoryGameReminderService.scheduleDaily(
      hour: hour,
      minute: minute,
      completedToday: await dailyReview.hasPlayedMemoryGameToday(),
    );
  } catch (_) {
    // Çalışma kaydı hatırlatıcı güncellenemese de geçerlidir.
  }
}

final _learningTtsProvider = Provider<FlutterTts>((ref) {
  final tts = FlutterTts();
  tts.setLanguage('en-US');
  tts.setSpeechRate(0.5);
  ref.onDispose(tts.stop);
  return tts;
});

// ─────────────────────────────────────────────────────────────────────────────
// Ana Ekran
// ─────────────────────────────────────────────────────────────────────────────

class LearningScreen extends ConsumerStatefulWidget {
  const LearningScreen({
    super.key,
    this.initialWordId,
    this.initialContentType,
    this.startInReview = false,
    this.resumeSession = false,
    this.startDailyPlan = false,
    this.learningUnitId,
  });

  final String? initialWordId;
  final LearningContentType? initialContentType;
  final bool startInReview;
  final bool resumeSession;

  /// Ana sayfadaki "Planı başlat" düğmesi: lobiyi atlayıp günlük planı
  /// doğrudan başlatır, böylece kullanıcı aynı şeye iki kez basmaz.
  final bool startDailyPlan;
  final String? learningUnitId;

  @override
  ConsumerState<LearningScreen> createState() => _LearningScreenState();
}

class _LearningScreenState extends ConsumerState<LearningScreen> {
  // null = oturum başlamadı
  LearningMode? _mode;
  String _level = 'B1';
  String _profileLevel = 'B1';
  LearningContentType? _selectedContentType;
  _SessionState _session = const _SessionState();
  bool _loading = false;
  bool _initializing = true;
  bool _answerInProgress = false;
  String? _sessionDate;
  String? _unitNotice;
  String? _unitDialogueId;

  @override
  void initState() {
    super.initState();
    _selectedContentType = widget.initialContentType;
    unawaited(_loadUserLevel());
  }

  Future<void> _loadUserLevel() async {
    try {
      // Önce profil, yoksa SharedPreferences
      final profile = ref.read(userProfileProvider).valueOrNull;
      if (profile != null) {
        if (mounted) {
          setState(() {
            _level = profile.level;
            _profileLevel = profile.level;
          });
        }
      } else {
        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getString('user_level');
        if (saved != null && mounted) {
          setState(() {
            _level = saved;
            _profileLevel = saved;
          });
        }
      }
      if (!mounted) return;
      final unitId = widget.learningUnitId;
      if (unitId != null && unitId.isNotEmpty) {
        await _startLearningUnit(unitId);
        return;
      }
      final wordId = widget.initialWordId;
      if (wordId != null && wordId.isNotEmpty) {
        final word =
            await ref.read(vocabularyRepositoryProvider).getWord(wordId);
        if (!mounted) return;
        if (word == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Kelime artık kullanılamıyor.')),
          );
          return;
        }
        // Words below the learner's level are not on the path and stay open.
        const levels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
        final belowStart =
            levels.indexOf(word.level) < levels.indexOf(_profileLevel);
        if (!belowStart) {
          final allowedIds = await ref
              .read(learningPathRepositoryProvider)
              .getStudyableWordIds(startLevel: _profileLevel);
          if (!allowedIds.contains(wordId)) {
            if (mounted) {
              setState(() => _unitNotice =
                  'Bu kelime henüz öğrenme yolunda açık değil. Önceki adımı tamamla.');
            }
            return;
          }
        }
        await _persistNewSession([word], LearningMode.mixed);
        setState(() {
          _level = word.level;
          _mode = LearningMode.mixed;
          _session = _SessionState(queue: [word]);
        });
        return;
      }
      final contentType = widget.initialContentType;
      if (contentType != null && contentType != LearningContentType.dialogue) {
        return;
      }
      if (widget.resumeSession && await _restoreSession()) return;
      if (!mounted) return;
      if (widget.startInReview) {
        await _startSession(LearningMode.review);
        return;
      }
      if (widget.startDailyPlan) await _startDailyPlan();
    } catch (_) {
      final requestedAction = widget.learningUnitId != null ||
          widget.initialWordId != null ||
          widget.resumeSession ||
          widget.startInReview ||
          widget.startDailyPlan;
      if (mounted && requestedAction) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Öğrenme içeriği yüklenemedi. Tekrar deneyebilirsin.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _initializing = false);
    }
  }

  Future<void> _startDailyPlan() async {
    // Plan sağlayıcısı otomatik kapanır; okuma bitene kadar canlı tut.
    final keepAlive =
        ref.listenManual(dailyVocabularySessionPlanProvider, (_, __) {});
    try {
      final plan = await ref.read(dailyVocabularySessionPlanProvider.future);
      if (!mounted || plan.words.isEmpty) return;
      await _startSession(LearningMode.newWords, plan: plan);
    } finally {
      keepAlive.close();
    }
  }

  Future<void> _startLearningUnit(String unitId) async {
    final path = await ref
        .read(learningPathRepositoryProvider)
        .getPath(startLevel: _profileLevel);
    if (path.requiresSignIn) {
      if (mounted) {
        setState(() => _unitNotice = 'Bu adımı açmak için hesabına giriş yap.');
      }
      return;
    }
    final step = path.step(unitId);
    if (step == null) {
      if (mounted) {
        setState(() => _unitNotice =
            'Bu öğrenme adımı bulunamadı veya mevcut seviyenin dışında.');
      }
      return;
    }
    _unitDialogueId = step.dialogueId;
    if (!step.hasDialogue) {
      if (mounted) {
        setState(() =>
            _unitNotice = 'Bu adıma bağlı aktif bir diyalog henüz eklenmemiş.');
      }
      return;
    }
    if (step.wordIds.isEmpty) {
      if (mounted) {
        setState(
            () => _unitNotice = 'Bu adıma henüz kelime eşlemesi eklenmemiş.');
      }
      return;
    }
    if (step.waitsForTomorrow) {
      if (mounted) {
        setState(() => _unitNotice = 'Bugünün durağını bitirdin. '
            'Bu durağın kelimeleri yarın açılacak.');
      }
      return;
    }
    if (!step.wordsUnlocked) {
      if (mounted) {
        setState(() => _unitNotice =
            'Bu adım kilitli. Önceki adımdaki diyaloğu tamamlamalısın.');
      }
      return;
    }
    if (step.dialogueUnlocked) {
      if (mounted) {
        setState(() => _unitNotice =
            'Bu adımın kelimeleri tamamlandı. Şimdi bağlı diyaloğu açabilirsin.');
      }
      return;
    }

    final unlearnedIds = step.unlearnedWordIds.toSet();
    // A stop can include phrasal verbs and fixed expressions too, so do not
    // narrow the query to plain vocabulary: every word of the stop counts.
    final words = await ref.read(vocabularyRepositoryProvider).getWords(
          level: step.levelCode,
          allowedWordIds: unlearnedIds,
        );
    if (!mounted) return;
    if (words.isEmpty) {
      setState(() => _unitNotice =
          'Bu adımdaki kelime kayıtları henüz sözlükte bulunamadı.');
      return;
    }
    _level = step.levelCode;
    await _startSession(LearningMode.newWords, customWords: words);
  }

  Future<bool> _restoreSession() async {
    try {
      final dailyReview = DailyReviewRepository(DatabaseHelper());
      final saved = await dailyReview.latestUnfinishedSession();
      if (saved == null || !mounted) return false;
      final ids = (saved['word_ids'] as List).cast<String>();
      if (ids.isEmpty) return false;
      final studyableIds = (await ref
              .read(learningPathRepositoryProvider)
              .getStudyableWordIds(startLevel: _profileLevel))
          .toSet();
      if (ids.any((id) => !studyableIds.contains(id))) return false;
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
    try {
      await _loadSession(
        mode,
        plan: plan,
        customWords: customWords,
        customLimit: customLimit,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _mode = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Oturum yüklenemedi. Bağlantını kontrol edip tekrar dene.'),
        ),
      );
    }
  }

  Future<void> _loadSession(
    LearningMode mode, {
    StudySessionPlan? plan,
    List<VocabularyWord>? customWords,
    int? customLimit,
  }) async {
    if (plan != null || (customWords != null && customWords.isNotEmpty)) {
      final candidates = plan?.words ??
          StudySessionPlan.fromWords(
            customWords!,
            requestedCount: customWords.length,
          ).words;
      final selectedWords = List<VocabularyWord>.unmodifiable(candidates);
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
    List<VocabularyWord> words;
    switch (mode) {
      case LearningMode.newWords:
        // ÖNCELİK 1: Bu seviyede daha önce takılınan / tekrar vakti gelen kelimeler!
        final candidateLists = await Future.wait([
          repo.getWords(
            level: _level,
            contentType: LearningContentType.vocabulary,
            dueOnly: true,
          ),
          repo.getWords(
            level: _level,
            contentType: LearningContentType.vocabulary,
            unseenOnly: true,
          ),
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
        final fallbackWords = await repo.getWords(
          level: _level,
          contentType: LearningContentType.vocabulary,
        );
        words = StudySessionPlan.newWords(
          dueWords: dueWords,
          unseenWords: unseenWords,
          fallbackWords: fallbackWords,
          requestedCount: sessionLimit,
        ).words;
      case LearningMode.review:
        final dueWords = await repo.getWordsForGroup(
          'review',
          contentType: LearningContentType.vocabulary,
          maxLevel: _level,
        );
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
        title: const Text('Açık kelime yok'),
        content: Text(
          'Bu seviyede şu an çalışabileceğin kelime bulunmuyor. Daha sonra tekrar deneyebilirsin.',
          style: TextStyle(color: context.appOnSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/dialogues');
            },
            child: const Text('Öğrenme yolunu gör'),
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
      final localPrevious = await vocabularyRepo.getLocalProgressFor(word.id);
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
        remembered: answer == WordAnswer.remembered,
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
      ref.invalidate(todayNewWordCountProvider);
      ref.invalidate(todayStudiedWordCountProvider);
      ref.invalidate(dailyStudyStreakProvider);
      ref.read(todayStudyWordsRevisionProvider.notifier).state++;
      ref.invalidate(wordGroupCountsProvider);

      final sync = _syncAnswerInBackground(
        userId: user?.id,
        wordId: word.id,
        catalogKey: word.catalogKey,
        wordText: word.word,
        contentType: word.contentType,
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
      );
      if (widget.learningUnitId != null) {
        await sync;
        ref.invalidate(learningPathProvider(_profileLevel));
      } else {
        unawaited(sync);
      }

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
    required String? catalogKey,
    required String wordText,
    required LearningContentType contentType,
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
    final level = _level;
    final wordRepo = userId == null ? null : ref.read(wordRepositoryProvider);
    // Ekrandan çıkılsa bile sayaçların yenilenebilmesi için kapsayıcıyı tut.
    final container = ProviderScope.containerOf(context, listen: false);
    if (userId != null && contentType != LearningContentType.collocation) {
      var cloudSyncStep = 'kelime eşleştirme';
      try {
        final cloudWordId = await wordRepo!.resolveCatalogWordId(
          wordId: wordId,
          catalogKey: catalogKey,
          word: wordText,
        );
        if (cloudWordId == null) {
          // Yalnızca uygulamayla gelen yerel kelime: ilerleme cihazda zaten
          // kaydedildi. Kullanıcıyı her kartta uyarmaya gerek yok.
          debugPrint('Word "$wordText" is local-only; skipped cloud sync.');
        } else {
          cloudSyncStep = 'ilerleme kaydı';
          await wordRepo.upsertProgress(
            userId: userId,
            wordId: cloudWordId,
            status: status,
            correctCount: correctCount,
            incorrectCount: incorrectCount,
            nextReviewAt: nextReviewAt,
            intervalDays: intervalDays,
            easeFactor: easeFactor,
            reviewStreak: reviewStreak,
          );
          cloudSyncStep = 'günlük çalışma kaydı';
          await wordRepo.recordStudyActivity(
            userId: userId,
            wordId: cloudWordId,
            correct: correct,
            isNew: isNew,
            dailyGoal: dailyGoal,
          );
          container.invalidate(userStatsProvider);
          container.invalidate(dueWordsProvider);
          container.invalidate(wordGroupCountsProvider);
        }
      } catch (error, stackTrace) {
        debugPrint('Word sync failed during $cloudSyncStep: $error');
        debugPrintStack(stackTrace: stackTrace);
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

    // Ana ekran widget'ını her cevapta değil, kısa bir sessizlikten sonra bir
    // kez güncelle. Tüm katalog yeniden yazıldığı için her kartta çalışması
    // kartlar arasında takılmaya yol açıyordu.
    _scheduleWidgetRefresh(() async {
      await _refreshMemoryGameReminder(dailyReview);
      await dailyReview.syncWidgetExposures();
      final allWords = await vocabularyRepo.getWords();
      final widgetProgress = await vocabularyRepo.getLocalProgress();
      await DailyWordWidgetService.refreshCatalog(
        allWords,
        progress: widgetProgress,
        level: level,
        dailyGoal: dailyGoal,
      );

      var remoteGoalCompletedDates = <String>{};
      if (userId != null && wordRepo != null) {
        try {
          remoteGoalCompletedDates =
              await wordRepo.fetchGoalCompletedStudyDateKeys(userId);
        } catch (_) {}
      }
      await dailyReview.syncWidgetProgress(
        dailyGoal: dailyGoal,
        additionalGoalCompletedDateKeys: remoteGoalCompletedDates,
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
      // After any session, point to the learning path's open dialogue.
      final pathStep = widget.learningUnitId == null
          ? ref
              .watch(learningPathProvider(_profileLevel))
              .valueOrNull
              ?.currentStep
          : null;
      final nextDialogueId = _unitDialogueId ??
          (pathStep != null && pathStep.dialogueUnlocked
              ? pathStep.dialogueId
              : null);
      return _SessionCompleteScreen(
        session: _session,
        level: _level,
        onRestart: () => _startSession(_mode ?? LearningMode.newWords),
        onRetryFailed: (failedWords) => _startSession(
          _mode ?? LearningMode.newWords,
          customWords: failedWords,
        ),
        onHome: widget.learningUnitId == null
            ? _resetSession
            : () => context.go('/dialogues'),
        onOpenDialogue: nextDialogueId == null
            ? null
            : () => context.push(
                  '/dialogues/${Uri.encodeComponent(nextDialogueId)}',
                ),
        dialogueActionLabel: _unitDialogueId != null
            ? 'Öğrenme yolu diyaloğuna geç'
            : 'Sıradaki diyaloğu aç',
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

    if (widget.learningUnitId != null && _unitNotice != null) {
      return _LearningUnitNotice(
        message: _unitNotice!,
        dialogueId: _unitDialogueId,
        onBack: () => context.go('/dialogues'),
        onOpenDialogue: _unitDialogueId == null
            ? null
            : () => context.go('/dialogues/$_unitDialogueId'),
      );
    }

    // Başlangıç ekranı
    final selectedContentType = _selectedContentType;
    if (selectedContentType != null &&
        selectedContentType != LearningContentType.dialogue) {
      return _CategoryLearningLobby(
        level: _level,
        contentType: selectedContentType,
        onBack: () => context.go('/learn'),
        onStart: (plan) => _startSession(
          LearningMode.newWords,
          plan: plan,
        ),
      );
    }
    return _LobbyScreen(
      level: _level,
      onStart: (mode, {plan, limit}) =>
          _startSession(mode, plan: plan, customLimit: limit),
    );
  }
}
