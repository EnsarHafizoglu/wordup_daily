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
    this.initialContentType,
    this.startInReview = false,
    this.resumeSession = false,
    this.learningUnitId,
  });

  final String? initialWordId;
  final LearningContentType? initialContentType;
  final bool startInReview;
  final bool resumeSession;
  final String? learningUnitId;

  @override
  ConsumerState<LearningScreen> createState() => _LearningScreenState();
}

class _LearningScreenState extends ConsumerState<LearningScreen> {
  // null = oturum baÅŸlamadÄ±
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
      // Ã–nce profil, yoksa SharedPreferences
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
        final allowedIds = await ref
            .read(learningPathRepositoryProvider)
            .getStudyableWordIds(levelCap: _profileLevel);
        if (!allowedIds.contains(wordId)) {
          if (mounted) {
            setState(() => _unitNotice =
                'Bu kelime henüz öğrenme yolunda açık değil. Önceki adımı tamamla.');
          }
          return;
        }
        final word =
            await ref.read(vocabularyRepositoryProvider).getWord(wordId);
        if (!mounted) return;
        if (word == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Kelime artık kullanılamıyor.')),
          );
          return;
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
      }
    } catch (_) {
      if (mounted) {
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

  Future<void> _startLearningUnit(String unitId) async {
    final path = await ref
        .read(learningPathRepositoryProvider)
        .getPath(levelCap: _profileLevel);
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
    final words = await ref.read(vocabularyRepositoryProvider).getWords(
          level: step.levelCode,
          contentType: LearningContentType.vocabulary,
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
              .getStudyableWordIds(levelCap: _profileLevel))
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
    if (userId != null && contentType != LearningContentType.collocation) {
      var cloudSyncStep = 'kelime eşleştirme';
      try {
        final wordRepo = ref.read(wordRepositoryProvider);
        final cloudWordId = await wordRepo.resolveCatalogWordId(
          wordId: wordId,
          catalogKey: catalogKey,
          word: wordText,
        );
        if (cloudWordId == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Bu kelime çevrimiçi sözlükte bulunamadı; cihazda kaydedildi.',
                ),
              ),
            );
          }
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
          ref.invalidate(userStatsProvider);
          ref.invalidate(dueWordsProvider);
          ref.invalidate(wordGroupCountsProvider);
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
      final featuredDialogue = widget.learningUnitId == null
          ? ref.watch(dailyFeaturedProvider).valueOrNull
          : null;
      final nextDialogueId = _unitDialogueId ??
          (featuredDialogue?.dialogueCompletedToday == false
              ? featuredDialogue?.dialogue?.id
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
            : 'Günün diyaloğunu aç',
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

// ─────────────────────────────────────────────────────────────────────────────
// Lobby (Mod Seçim) Ekranı
// ─────────────────────────────────────────────────────────────────────────────

final _categorySessionPlanProvider = FutureProvider.autoDispose
    .family<StudySessionPlan, ({String level, LearningContentType type})>(
        (ref, args) async {
  final level = args.level;
  final contentType = args.type;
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
    repo.getWords(
      level: level,
      contentType: contentType,
      dueOnly: true,
    ),
    repo.getWords(
      level: level,
      contentType: contentType,
      unseenOnly: true,
    ),
  ]);
  final dueWords = candidates[0];
  final unseenWords = candidates[1];
  final fallbackWords = await repo.getWords(
    level: level,
    contentType: contentType,
  );
  return StudySessionPlan.newWords(
    dueWords: dueWords,
    unseenWords: unseenWords,
    fallbackWords: fallbackWords,
    requestedCount: requestedCount,
  );
});

class _CategoryLearningLobby extends ConsumerWidget {
  const _CategoryLearningLobby({
    required this.level,
    required this.contentType,
    required this.onBack,
    required this.onStart,
  });

  final String level;
  final LearningContentType contentType;
  final VoidCallback onBack;
  final ValueChanged<StudySessionPlan> onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planAsync = ref.watch(_categorySessionPlanProvider(
      (level: level, type: contentType),
    ));
    final plan = planAsync.valueOrNull;
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final goal = (profile?.dailyGoal ?? 10).clamp(1, 30);
    final studied = ref.watch(todayStudiedWordCountProvider).valueOrNull ?? 0;
    final progress = (studied / goal).clamp(0.0, 1.0).toDouble();
    final accent = contentType == LearningContentType.vocabulary
        ? const Color(0xFF54836D)
        : const Color(0xFFAD8050);

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton.filledTonal(
                        onPressed: onBack,
                        icon: const Icon(Icons.arrow_back_rounded),
                        tooltip: 'Öğren sayfasına dön',
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'ÖĞRENME PLANI',
                        style: TextStyle(
                          color: context.appOnSurfaceMuted,
                          fontSize: 10,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => context.go('/level-selection/edit'),
                        icon: const Icon(Icons.tune_rounded, size: 16),
                        label: Text(level),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    contentType.label,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          letterSpacing: -.5,
                        ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Kartlara geçmeden önce bugünkü seansını gözden geçir.',
                    style: TextStyle(
                      color: context.appOnSurfaceVariant,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF24493D), Color(0xFF376B58)],
                      ),
                      borderRadius: BorderRadius.circular(25),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF24493D).withValues(alpha: .18),
                          blurRadius: 22,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'BUGÜNÜN SEANSI',
                                style: TextStyle(
                                  color: Color(0xFFD9B77B),
                                  fontSize: 10,
                                  letterSpacing: 1.1,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 9),
                              Text(
                                planAsync.isLoading
                                    ? 'Seans hazırlanıyor'
                                    : planAsync.hasError
                                        ? 'Seans yüklenemedi'
                                        : '${plan?.wordCount ?? 0} kelime hazır',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 23,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Seviye $level · ${contentType.shortLabel} çalışması',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: .76),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        _GoalMapBadge(
                          progress: progress,
                          studied: studied,
                          goal: goal,
                          accent: accent,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(17),
                    decoration: BoxDecoration(
                      color: context.appSurface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: context.appOutline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.route_rounded, color: accent, size: 18),
                            const SizedBox(width: 7),
                            Text(
                              'GÖREV ROTASI',
                              style: TextStyle(
                                color: context.appOnSurfaceMuted,
                                fontSize: 10,
                                letterSpacing: 1,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${plan?.wordCount ?? 0} durak',
                              style: TextStyle(
                                color: accent,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 15),
                        Row(
                          children: [
                            Expanded(
                              child: _QuestStop(
                                icon: Icons.replay_rounded,
                                label: 'Tekrar',
                                count: plan?.dueWordCount ?? 0,
                                color: const Color(0xFFAD8050),
                              ),
                            ),
                            _QuestConnector(color: accent),
                            Expanded(
                              child: _QuestStop(
                                icon: Icons.auto_stories_rounded,
                                label: 'Yeni',
                                count: (plan?.wordCount ?? 0) -
                                    (plan?.dueWordCount ?? 0),
                                color: accent,
                              ),
                            ),
                            _QuestConnector(color: accent),
                            Expanded(
                              child: _QuestStop(
                                icon: Icons.flag_rounded,
                                label: 'Bitiş',
                                count: null,
                                color: const Color(0xFFBD765E),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: planAsync.isLoading
                          ? null
                          : planAsync.hasError
                              ? () => ref.invalidate(
                                    _categorySessionPlanProvider(
                                      (level: level, type: contentType),
                                    ),
                                  )
                              : plan == null || plan.words.isEmpty
                                  ? null
                                  : () => onStart(plan),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFD89A54),
                        foregroundColor: const Color(0xFF2E3028),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(17),
                        ),
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                        elevation: 3,
                        shadowColor:
                            const Color(0xFFD89A54).withValues(alpha: .32),
                      ),
                      icon: Icon(planAsync.hasError
                          ? Icons.refresh_rounded
                          : Icons.play_arrow_rounded),
                      label: Text(
                        planAsync.isLoading
                            ? 'Seans hazırlanıyor…'
                            : planAsync.hasError
                                ? 'Tekrar dene'
                                : plan == null || plan.words.isEmpty
                                    ? 'Şimdilik çalışılacak kelime yok'
                                    : 'Rotaya başla · ${plan.wordCount} kelime',
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Text(
                      'Her kartta cevabını hatırlamaya çalış; sonra kendini değerlendir.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.appOnSurfaceMuted,
                        fontSize: 11,
                        height: 1.4,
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

class _GoalMapBadge extends StatelessWidget {
  const _GoalMapBadge({
    required this.progress,
    required this.studied,
    required this.goal,
    required this.accent,
  });

  final double progress;
  final int studied;
  final int goal;
  final Color accent;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 91,
        height: 94,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Transform.rotate(
              angle: .17,
              child: Container(
                width: 53,
                height: 70,
                decoration: BoxDecoration(
                  color: const Color(0xFFF4EBDD),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x550D3028),
                      blurRadius: 10,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                child:
                    Icon(Icons.auto_stories_rounded, color: accent, size: 25),
              ),
            ),
            SizedBox(
              width: 60,
              height: 60,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 5,
                    backgroundColor: const Color(0xFF24493D),
                    valueColor: const AlwaysStoppedAnimation(
                      Color(0xFFFFD27D),
                    ),
                  ),
                  Text(
                    '$studied/$goal',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const Positioned(
              right: 1,
              top: 1,
              child: Icon(Icons.auto_awesome_rounded,
                  color: Color(0xFFFFD27D), size: 19),
            ),
          ],
        ),
      );
}

class _QuestStop extends StatelessWidget {
  const _QuestStop({
    required this.icon,
    required this.label,
    required this.count,
    required this.color,
  });

  final IconData icon;
  final String label;
  final int? count;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .13),
              shape: BoxShape.circle,
              border:
                  Border.all(color: color.withValues(alpha: .4), width: 1.5),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              color: context.appOnSurfaceVariant,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (count != null)
            Text(
              '$count kelime',
              style: TextStyle(
                color: context.appOnSurfaceMuted,
                fontSize: 9,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      );
}

class _QuestConnector extends StatelessWidget {
  const _QuestConnector({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: SizedBox(
          width: 20,
          child: Row(
            children: List.generate(
              3,
              (index) => Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  color: color.withValues(alpha: .28 + index * .1),
                ),
              ),
            ),
          ),
        ),
      );
}

class _LobbyScreen extends ConsumerWidget {
  final String level;
  final void Function(
    LearningMode mode, {
    StudySessionPlan? plan,
    int? limit,
  }) onStart;

  const _LobbyScreen({required this.level, required this.onStart});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meta = _cefrMeta[level];
    final scheme = Theme.of(context).colorScheme;
    final planAsync = ref.watch(dailyVocabularySessionPlanProvider);
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final dailyGoal = (profile?.dailyGoal ?? 10).clamp(1, 30);
    final studied = ref.watch(todayStudiedWordCountProvider).valueOrNull ?? 0;
    final goalCompleted = studied >= dailyGoal;
    final plan = planAsync.valueOrNull;
    final sessionSize = plan?.wordCount ?? 0;
    final dueCount = plan?.dueWordCount ?? 0;
    final progress = (studied / dailyGoal).clamp(0.0, 1.0).toDouble();
    final isBeginner = level == 'A1';

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Öğren',
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(fontWeight: FontWeight.w900)),
                      ),
                      Material(
                        color: context.appSurface,
                        borderRadius: BorderRadius.circular(22),
                        child: InkWell(
                          onTap: () => context.go('/level-selection/edit'),
                          borderRadius: BorderRadius.circular(22),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            child: Text(
                                '$level · ${meta?.label ?? 'Başlangıç'}',
                                style: TextStyle(
                                    color: scheme.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(19),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF24493D), Color(0xFF376B58)],
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF24493D).withValues(alpha: .2),
                          blurRadius: 24,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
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
                                    goalCompleted
                                        ? 'GÜNLÜK HEDEF TAMAMLANDI'
                                        : 'BUGÜNÜN ÖĞRENME PLANI',
                                    style: const TextStyle(
                                      color: Color(0xFFD9B77B),
                                      fontSize: 10,
                                      letterSpacing: 1.1,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 9),
                                  Text(
                                    planAsync.isLoading
                                        ? 'Planın hazırlanıyor'
                                        : planAsync.hasError
                                            ? 'Plan yüklenemedi'
                                            : goalCompleted
                                                ? 'İstersen devam et'
                                                : 'Küçük adımlar, büyük ilerleme.',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      height: 1.2,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    planAsync.hasError
                                        ? 'Tekrar deneyerek planını yenileyebilirsin.'
                                        : '$sessionSize kelimelik seans · ${dueCount > 0 ? '$dueCount tekrar' : 'yeni kelimeler'}',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: .72),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 58,
                              height: 58,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  CircularProgressIndicator(
                                    value: progress,
                                    strokeWidth: 5,
                                    backgroundColor:
                                        Colors.white.withValues(alpha: .18),
                                    valueColor: const AlwaysStoppedAnimation(
                                      Color(0xFFD9B77B),
                                    ),
                                  ),
                                  Text(
                                    '$studied/$dailyGoal',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 17),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton(
                            onPressed: planAsync.isLoading || sessionSize == 0
                                ? (planAsync.hasError
                                    ? () => ref.invalidate(
                                        dailyVocabularySessionPlanProvider)
                                    : null)
                                : () =>
                                    onStart(LearningMode.newWords, plan: plan),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFF4EBDD),
                              foregroundColor: const Color(0xFF24493D),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15)),
                              textStyle: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w900),
                            ),
                            child: Text(
                              planAsync.isLoading
                                  ? 'Kelimeler hazırlanıyor…'
                                  : planAsync.hasError
                                      ? 'Tekrar dene'
                                      : goalCompleted
                                          ? 'Ek çalışma başlat · $sessionSize kelime'
                                          : 'Çalışmaya başla · $sessionSize kelime',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        if (!planAsync.isLoading &&
                            !planAsync.hasError &&
                            sessionSize == 0) ...[
                          const SizedBox(height: 9),
                          Text(
                            'Bu seviyede yeni kelime kalmadı. Tekrar bölümünden çalışabilirsin.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: .76),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 17),
                  Text('Ne öğrenmek istersin?',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 10),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final tileWidth = constraints.maxWidth;
                      const tileHeight = 82.0;
                      return Column(
                        children: [
                          _StudyCategoryTile(
                            width: tileWidth,
                            height: tileHeight,
                            icon: Icons.translate_rounded,
                            title: 'Kelimeler',
                            subtitle: 'Günlük sözcükler',
                            accent: const Color(0xFF4F8065),
                            onTap: () => context.go('/learn?type=vocabulary'),
                          ),
                          const SizedBox(height: 8),
                          _StudyCategoryTile(
                            width: tileWidth,
                            height: tileHeight,
                            icon: Icons.lightbulb_outline_rounded,
                            title: 'Deyimler',
                            subtitle: isBeginner
                                ? 'A2’den başlar'
                                : 'Günlük deyimler',
                            locked: isBeginner,
                            accent: const Color(0xFFA47B48),
                            onTap: isBeginner
                                ? null
                                : () => context.go('/learn?type=idiom'),
                          ),
                          const SizedBox(height: 8),
                          _StudyCategoryTile(
                            width: tileWidth,
                            height: tileHeight,
                            icon: Icons.chat_bubble_outline_rounded,
                            title: 'Öğrenme yolu',
                            subtitle: 'Kelimelerden diyaloğa ilerle',
                            accent: const Color(0xFF627F8E),
                            onTap: () => context.push('/dialogues'),
                          ),
                          const SizedBox(height: 8),
                          _StudyCategoryTile(
                            width: tileWidth,
                            height: tileHeight,
                            icon: Icons.replay_rounded,
                            title: 'Tekrar',
                            subtitle: 'Tekrar zamanı gelenler',
                            accent: const Color(0xFFA57666),
                            onTap: () => context.go('/learn?mode=review'),
                          ),
                        ],
                      );
                    },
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

class _StudyCategoryTile extends StatelessWidget {
  const _StudyCategoryTile({
    required this.width,
    required this.height,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.accent,
    this.locked = false,
  });

  final double width;
  final double height;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Color accent;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(19),
      side: BorderSide(color: accent.withValues(alpha: .27)),
    );
    return SizedBox(
      width: width,
      height: height,
      child: Material(
        color: Colors.transparent,
        shape: shape,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: Ink(
            decoration: BoxDecoration(
              color: Color.lerp(context.appSurface, accent, .24),
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: accent.withValues(alpha: .27)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(width: 4, color: accent),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(13, 9, 12, 9),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: .14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: accent.withValues(alpha: .25)),
                          ),
                          alignment: Alignment.center,
                          child: Icon(icon, size: 21, color: accent),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.appOnSurface,
                                  fontSize: 15,
                                  height: 1.1,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -.2,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.appOnSurfaceVariant,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 31,
                          height: 31,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: .12),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            locked
                                ? Icons.lock_outline_rounded
                                : Icons.arrow_outward_rounded,
                            size: 16,
                            color: accent,
                          ),
                        ),
                      ],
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
                  padding: const EdgeInsets.fromLTRB(14, 5, 14, 0),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => _showQuitDialog(context),
                        icon: const Icon(Icons.close_rounded),
                        style: IconButton.styleFrom(
                          backgroundColor: context.appSurfaceVariant,
                          foregroundColor: context.appOnSurface,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'KELİME YOLCULUĞU',
                                  style: TextStyle(
                                    color: context.appOnSurfaceMuted,
                                    fontSize: 9,
                                    letterSpacing: 1,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${widget.session.currentIndex + 1} / ${widget.session.queue.length}',
                                  style: TextStyle(
                                    color: context.appOnSurface,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: progress,
                                backgroundColor: context.appOutline,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  AppTheme.accent,
                                ),
                                minHeight: 7,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(Icons.check_circle_rounded,
                                    size: 13, color: AppTheme.primary),
                                const SizedBox(width: 3),
                                Text(
                                  '${widget.session.correct}',
                                  style: const TextStyle(
                                    color: AppTheme.primaryDark,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Icon(Icons.refresh_rounded,
                                    size: 13, color: AppTheme.error),
                                const SizedBox(width: 3),
                                Text(
                                  '${widget.session.wrong}',
                                  style: const TextStyle(
                                    color: AppTheme.error,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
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
                          .min(constraints.maxHeight * 0.72, 390.0)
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
                                  offset: const Offset(7, 5),
                                  child: Transform.rotate(
                                    angle: .018,
                                    child: Container(
                                      width: cardWidth - 6,
                                      height: cardHeight - 4,
                                      decoration: BoxDecoration(
                                        color: context.appSurfaceVariant,
                                        borderRadius: BorderRadius.circular(29),
                                        border: Border.all(
                                          color: context.appOutline,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Transform.translate(
                                  offset: const Offset(-4, 2),
                                  child: Transform.rotate(
                                    angle: -.012,
                                    child: Container(
                                      width: cardWidth - 3,
                                      height: cardHeight - 2,
                                      decoration: BoxDecoration(
                                        color: Color.lerp(
                                            context.appSurface, color, .12)!,
                                        borderRadius: BorderRadius.circular(29),
                                      ),
                                    ),
                                  ),
                                ),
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

class _FlashcardPalette {
  _FlashcardPalette(BuildContext context, Color levelColor)
      : surface = context.appSurface,
        border = context.appOutline,
        text = context.appOnSurface,
        secondary = context.appOnSurfaceVariant,
        exampleSurface = Theme.of(context).brightness == Brightness.dark
            ? Color.lerp(context.appSurface, context.appSurfaceVariant, .78)!
            : Colors.white.withValues(alpha: .72),
        accent = Theme.of(context).brightness == Brightness.dark
            ? HSLColor.fromColor(levelColor)
                .withLightness(.68)
                .withSaturation(.48)
                .toColor()
            : levelColor,
        header = Theme.of(context).brightness == Brightness.dark
            ? HSLColor.fromColor(levelColor)
                .withLightness(.34)
                .withSaturation(.42)
                .toColor()
            : levelColor;

  final Color surface;
  final Color border;
  final Color text;
  final Color secondary;
  final Color exampleSurface;
  final Color accent;
  final Color header;
}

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
    final palette = _FlashcardPalette(context, color);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: palette.border, width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF071C16).withValues(alpha: .32),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 13, 16, 13),
            decoration: BoxDecoration(
              color: palette.header,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: Row(children: [
              const Icon(Icons.bookmark_rounded,
                  size: 16, color: Color(0xFFE7C47A)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('KELİME KARTI',
                    style: TextStyle(
                      color: Color(0xFFE8E7D8),
                      fontSize: 10,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w900,
                    )),
              ),
              Text('${word.level}  /  ${meta?.label ?? ''}',
                  style: const TextStyle(
                    color: Color(0xFFF0D594),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  )),
            ]),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 14),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: math.max(0, constraints.maxHeight - 30),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: palette.accent.withValues(alpha: .12),
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: palette.accent.withValues(alpha: .28),
                              width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: palette.accent.withValues(alpha: .12),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Icon(Icons.auto_awesome_rounded,
                            color: palette.accent, size: 23),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        word.word,
                        style: TextStyle(
                          fontSize: 39,
                          height: 1.05,
                          fontWeight: FontWeight.w900,
                          color: palette.text,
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
                            color: palette.secondary,
                            fontSize: 16,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],

                      const SizedBox(height: 13),

                      // KonuÅŸma tÃ¼rÃ¼
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: palette.accent.withValues(alpha: .1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          word.partOfSpeech,
                          style: TextStyle(
                            color: palette.accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),

                      const SizedBox(height: 13),

                      // TTS butonu
                      GestureDetector(
                        onTap: () => speakEnglish(tts, word.word),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 10),
                          decoration: BoxDecoration(
                            color: palette.accent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: palette.accent.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.volume_up_rounded,
                                  color: palette.accent, size: 18),
                              const SizedBox(width: 6),
                              Text(
                                'Seslendir',
                                style: TextStyle(
                                  color: palette.accent,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      Text(
                        'KELİMEYİ HATIRLA',
                        style: TextStyle(
                          color: palette.secondary,
                          fontSize: 9,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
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
    final palette = _FlashcardPalette(context, color);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: palette.border, width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF071C16).withValues(alpha: .32),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 13, 16, 13),
            decoration: BoxDecoration(
              color: palette.header,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: Row(children: [
              const Icon(Icons.auto_awesome_rounded,
                  size: 16, color: Color(0xFFE7C47A)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('ANLAMI KEŞFET',
                    style: TextStyle(
                      color: Color(0xFFE8E7D8),
                      fontSize: 10,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w900,
                    )),
              ),
              Text('${word.level}  /  ${meta?.label ?? ''}',
                  style: const TextStyle(
                    color: Color(0xFFF0D594),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  )),
            ]),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: math.max(0, constraints.maxHeight - 36),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Kelime (kÃ¼Ã§Ã¼k)
                      Text(
                        word.word,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: palette.accent,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        word.meaningTr,
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          color: palette.text,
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
                          color: palette.exampleSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: palette.accent.withValues(alpha: .24)),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Icon(Icons.format_quote_rounded,
                                    size: 14, color: palette.accent),
                                const SizedBox(width: 4),
                                Text(
                                  'Örnek',
                                  style: TextStyle(
                                    color: palette.accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                GestureDetector(
                                  onTap: () =>
                                      speakEnglish(tts, word.exampleEn),
                                  child: Icon(Icons.volume_up_rounded,
                                      size: 16, color: palette.accent),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              word.exampleEn,
                              style: TextStyle(
                                fontSize: 13,
                                color: palette.text,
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
                                color: palette.secondary,
                                height: 1.4,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ).animate().fadeIn(delay: 150.ms, duration: 300.ms),

                      const SizedBox(height: 12),
                    ],
                  ),
                ),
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
      padding: const EdgeInsets.fromLTRB(20, 5, 20, 0),
      child: SizedBox(
        width: double.infinity,
        height: 43,
        child: OutlinedButton.icon(
          onPressed: onTap,
          icon: const Icon(Icons.flip_rounded, size: 17),
          label: const Text('Kartı çevir · cevabı gör'),
          style: OutlinedButton.styleFrom(
            foregroundColor: context.appPrimaryDark,
            side: BorderSide(
                color: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: .45)),
            backgroundColor: Theme.of(context)
                .colorScheme
                .primaryContainer
                .withValues(alpha: .32),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            textStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Oturum Tamamlama EkranÄ±
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class _LearningUnitNotice extends StatelessWidget {
  const _LearningUnitNotice({
    required this.message,
    required this.onBack,
    this.dialogueId,
    this.onOpenDialogue,
  });

  final String message;
  final String? dialogueId;
  final VoidCallback onBack;
  final VoidCallback? onOpenDialogue;

  @override
  Widget build(BuildContext context) {
    final canOpenDialogue = dialogueId != null && onOpenDialogue != null;
    return Scaffold(
      backgroundColor: context.appBackground,
      appBar: AppBar(title: const Text('Öğrenme adımı')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                canOpenDialogue
                    ? Icons.chat_bubble_outline_rounded
                    : Icons.lock_outline_rounded,
                color: Theme.of(context).colorScheme.primary,
                size: 46,
              ),
              const SizedBox(height: 14),
              Text(message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.appOnSurface,
                    fontSize: 15,
                    height: 1.45,
                    fontWeight: FontWeight.w700,
                  )),
              const SizedBox(height: 18),
              if (canOpenDialogue)
                FilledButton.icon(
                  onPressed: onOpenDialogue,
                  icon: const Icon(Icons.chat_rounded),
                  label: const Text('Diyaloğu aç'),
                ),
              TextButton.icon(
                onPressed: onBack,
                icon: const Icon(Icons.route_rounded),
                label: const Text('Öğrenme yoluna dön'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionNextStep extends StatelessWidget {
  const _SessionNextStep({
    required this.missedCount,
    required this.hasDialogue,
  });

  final int missedCount;
  final bool hasDialogue;

  @override
  Widget build(BuildContext context) {
    final Color accent;
    final IconData icon;
    final String title;
    final String message;
    if (missedCount > 0) {
      accent = Theme.of(context).colorScheme.error;
      icon = Icons.refresh_rounded;
      title = 'Sıradaki: zorlandığın kelimeleri pekiştir';
      message = '$missedCount kelime tekrar listene eklendi.';
    } else if (hasDialogue) {
      accent = Theme.of(context).colorScheme.primary;
      icon = Icons.forum_outlined;
      title = 'Sıradaki: günün diyaloğu';
      message = 'Kelimeleri tamamladın. Şimdi öğrendiklerini diyalogda kullan.';
    } else {
      accent = const Color(0xFFB88950);
      icon = Icons.event_repeat_rounded;
      title = 'Tekrar planın güncellendi';
      message =
          'Cevaplarına göre kelimelerin tekrar zamanı kaydedildi. Sıradaki çalışmanı ana ekrandan seçebilirsin.';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: accent.withValues(alpha: .24)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 19),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: context.appOnSurface,
                        fontSize: 12,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 3),
                Text(message,
                    style: TextStyle(
                        color: context.appOnSurfaceVariant,
                        fontSize: 11,
                        height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionCompleteScreen extends StatelessWidget {
  final _SessionState session;
  final String level;
  final VoidCallback onRestart;
  final ValueChanged<List<VocabularyWord>> onRetryFailed;
  final VoidCallback onHome;
  final VoidCallback? onOpenDialogue;
  final String dialogueActionLabel;

  const _SessionCompleteScreen({
    required this.session,
    required this.level,
    required this.onRestart,
    required this.onRetryFailed,
    required this.onHome,
    this.dialogueActionLabel = 'Diyaloğa geç',
    this.onOpenDialogue,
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

                  const SizedBox(height: 14),
                  _SessionNextStep(
                    missedCount: wrong,
                    hasDialogue: onOpenDialogue != null,
                  ),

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
                  if (onOpenDialogue != null) ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: onOpenDialogue,
                        icon: const Icon(Icons.chat_bubble_outline_rounded),
                        label: Text(dialogueActionLabel),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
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
