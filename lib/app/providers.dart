// lib/app/providers.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/utils/daily_featured.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/word_repository.dart';
import '../data/repositories/vocabulary_repository.dart';
import '../data/repositories/dialogue_repository.dart';
import '../data/repositories/learning_path_repository.dart';
import '../data/models/user_profile.dart';
import '../data/models/learning_unit.dart';
import '../data/models/learning_content_type.dart';
import '../data/models/vocabulary_word.dart';
import '../database/database_helper.dart';
import '../data/repositories/daily_review_repository.dart';
import '../features/learning/study_session_plan.dart';

final appThemeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.light);

// Supabase Client Provider
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

// Repository Providers
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(supabaseClientProvider));
});

final wordRepositoryProvider = Provider<WordRepository>((ref) {
  return WordRepository(ref.watch(supabaseClientProvider));
});

final vocabularyRepositoryProvider = Provider<VocabularyRepository>((ref) {
  return VocabularyRepository(
    DatabaseHelper(),
    ref.watch(supabaseClientProvider),
  );
});

// Auth State Provider
final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

// Current User Provider
final currentUserProvider = Provider<User?>((ref) {
  final authState = ref.watch(authStateProvider);
  return authState.whenOrNull(
    data: (state) => state.session?.user,
  );
});

// User Profile Provider
final userProfileProvider = FutureProvider<UserProfile?>((ref) async {
  final user = ref.watch(currentUserProvider) ??
      ref.watch(supabaseClientProvider).auth.currentUser;
  if (user == null) return null;

  final authRepo = ref.watch(authRepositoryProvider);
  return authRepo.fetchProfile(user.id);
});

// User Stats Provider
final userStatsProvider = FutureProvider<Map<String, int>>((ref) async {
  final user = ref.watch(currentUserProvider) ??
      ref.watch(supabaseClientProvider).auth.currentUser;
  if (user == null) {
    final local =
        await ref.watch(vocabularyRepositoryProvider).getLocalProgress();
    return {
      'total': local.length,
      'new': local.values.where((e) => e['status'] == 'new').length,
      'learning': local.values.where((e) => e['status'] == 'learning').length,
      'review': local.values.where((e) => e['status'] == 'review').length,
      'mastered': local.values.where((e) => e['status'] == 'mastered').length,
    };
  }

  final wordRepo = ref.watch(wordRepositoryProvider);
  final localProgress =
      await ref.watch(vocabularyRepositoryProvider).getLocalProgress();
  try {
    return await wordRepo.fetchUserStats(
      user.id,
      localProgress: localProgress,
    );
  } catch (_) {
    final local =
        await ref.watch(vocabularyRepositoryProvider).getLocalProgress();
    return {
      'total': local.length,
      'new': local.values.where((e) => e['status'] == 'new').length,
      'learning': local.values.where((e) => e['status'] == 'learning').length,
      'review': local.values.where((e) => e['status'] == 'review').length,
      'mastered': local.values.where((e) => e['status'] == 'mastered').length,
    };
  }
});

// Due Words Provider — bugün tekrar edilecek kelimeler
final dueWordsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(currentUserProvider) ??
      ref.watch(supabaseClientProvider).auth.currentUser;
  if (user == null) return [];

  final wordRepo = ref.watch(wordRepositoryProvider);
  return wordRepo.fetchDueWords(user.id);
});

final todayNewWordCountProvider = FutureProvider<int>((ref) async {
  final user = ref.watch(currentUserProvider) ??
      ref.watch(supabaseClientProvider).auth.currentUser;
  final repository = DailyReviewRepository(DatabaseHelper());
  if (user != null) {
    final localCount = await repository.getTodayNewWordCount();
    try {
      final remoteCount = await ref
          .watch(wordRepositoryProvider)
          .fetchTodayNewWordCount(user.id);
      return remoteCount > localCount ? remoteCount : localCount;
    } catch (_) {
      // This local fallback is account-scoped in SQLite.
      return localCount;
    }
  }
  await repository.syncWidgetExposures();
  return repository.getTodayNewWordCount();
});

final todayStudiedWordCountProvider = FutureProvider<int>((ref) async {
  final user = ref.watch(currentUserProvider) ??
      ref.watch(supabaseClientProvider).auth.currentUser;
  final repository = DailyReviewRepository(DatabaseHelper());
  final localCount = await repository.getTodayStudyWordCount();
  if (user == null) return localCount;
  try {
    final remoteCount = await ref
        .watch(wordRepositoryProvider)
        .fetchTodayStudyWordCount(user.id);
    return remoteCount > localCount ? remoteCount : localCount;
  } catch (_) {
    // Keep the account-scoped device count available when sync is offline.
    return localCount;
  }
});

final dailyStudyStreakProvider =
    FutureProvider<DailyStreakSummary>((ref) async {
  final repository = DailyReviewRepository(DatabaseHelper());
  final user = ref.watch(currentUserProvider) ??
      ref.watch(supabaseClientProvider).auth.currentUser;
  final dailyGoal = ref.watch(userProfileProvider).valueOrNull?.dailyGoal ?? 10;
  var remoteGoalCompletedDates = <String>{};
  if (user != null) {
    try {
      remoteGoalCompletedDates = await ref
          .watch(wordRepositoryProvider)
          .fetchGoalCompletedStudyDateKeys(user.id);
    } catch (_) {
      // Use the device history when remote activity is unavailable.
    }
  }
  return repository.getStreakSummary(
    dailyGoal: dailyGoal,
    additionalGoalCompletedDateKeys: remoteGoalCompletedDates,
  );
});

final wordGroupCountsProvider = FutureProvider<Map<String, int>>((ref) async {
  final level = ref.watch(userProfileProvider).valueOrNull?.level;
  return ref.watch(vocabularyRepositoryProvider).getWordGroupCounts(
        contentType: LearningContentType.vocabulary,
        maxLevel: level,
      );
});

/// The home screen and the learning lobby share the same due-first daily plan.
final dailyVocabularySessionPlanProvider =
    FutureProvider.autoDispose<StudySessionPlan>((ref) async {
  ref.watch(todayStudyWordsRevisionProvider);
  final profile = ref.watch(userProfileProvider).valueOrNull;
  final level = profile?.level ?? 'A1';
  final goal = profile?.dailyGoal ?? 10;
  final studied = await ref.watch(todayStudiedWordCountProvider.future);
  final remaining = goal - studied;
  final requestedCount = remaining > 0 ? remaining : 10;
  final repository = ref.watch(vocabularyRepositoryProvider);
  final results = await Future.wait([
    repository.getWords(
      level: level,
      contentType: LearningContentType.vocabulary,
      dueOnly: true,
    ),
    repository.getWords(
      level: level,
      contentType: LearningContentType.vocabulary,
      unseenOnly: true,
    ),
  ]);
  final fallbackWords = await repository.getWords(
    level: level,
    contentType: LearningContentType.vocabulary,
  );
  return StudySessionPlan.newWords(
    dueWords: results[0],
    unseenWords: results[1],
    fallbackWords: fallbackWords,
    requestedCount: requestedCount,
  );
});

final learningPathRepositoryProvider = Provider<LearningPathRepository>((ref) {
  return LearningPathRepository(
    ref.watch(supabaseClientProvider),
    ref.watch(vocabularyRepositoryProvider),
  );
});

final learningPathProvider = FutureProvider.autoDispose
    .family<LearningPathSnapshot, String>((ref, levelCap) {
  ref.watch(todayStudyWordsRevisionProvider);
  return ref.watch(learningPathRepositoryProvider).getPath(levelCap: levelCap);
});

final dialogueRepositoryProvider = Provider<DialogueRepository>((ref) {
  return DialogueRepository(
    ref.watch(supabaseClientProvider),
    ref.watch(learningPathRepositoryProvider),
  );
});

final dailyFeaturedProvider = FutureProvider<DailyFeaturedContent>((ref) async {
  ref.watch(todayStudyWordsRevisionProvider);
  final level = ref.watch(userProfileProvider).valueOrNull?.level ?? 'A1';
  final repository = ref.watch(dialogueRepositoryProvider);
  final results = await Future.wait<dynamic>([
    ref.watch(vocabularyRepositoryProvider).getWords(maxLevel: level),
    repository.getDailyDialogue(level: level),
  ]);
  final words = results[0] as List<VocabularyWord>;
  final dialogue = results[1] as dynamic;
  final featured = DailyFeatured.pick(
    date: DateTime.now(),
    userLevel: level,
    words: words,
    dialogues: const [],
  );
  final dialogueCompletedToday = dialogue == null
      ? false
      : await repository.isCompletedOnDate(dialogue.id, DateTime.now());
  return DailyFeaturedContent(
    word: featured.word,
    dialogue: dialogue,
    dialogueCompletedToday: dialogueCompletedToday,
  );
});

final unfinishedStudySessionProvider =
    FutureProvider.autoDispose<Map<String, dynamic>?>((ref) async {
  ref.watch(todayStudyWordsRevisionProvider);
  return DailyReviewRepository(DatabaseHelper()).latestUnfinishedSession();
});

/// Refreshes the vocabulary list after a study answer is saved locally.
final todayStudyWordsRevisionProvider = StateProvider<int>((ref) => 0);

// Selected CEFR Level Provider (Learning ekranı için)
