// lib/app/providers.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/word_repository.dart';
import '../data/repositories/vocabulary_repository.dart';
import '../data/models/user_profile.dart';
import '../data/models/vocabulary_word.dart';
import '../database/database_helper.dart';
import '../data/repositories/daily_review_repository.dart';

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
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;

  final authRepo = ref.watch(authRepositoryProvider);
  return authRepo.fetchProfile(user.id);
});

// User Stats Provider
final userStatsProvider = FutureProvider<Map<String, int>>((ref) async {
  final user = ref.watch(currentUserProvider);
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
  try {
    return await wordRepo.fetchUserStats(user.id);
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
  final user = ref.watch(currentUserProvider);
  if (user == null) return [];

  final wordRepo = ref.watch(wordRepositoryProvider);
  return wordRepo.fetchDueWords(user.id);
});

final todayStudyCountProvider = FutureProvider<int>((ref) async {
  final repository = DailyReviewRepository(DatabaseHelper());
  await repository.syncWidgetExposures();
  final localCount = await repository.getTodayNewWordCount();
  final user = ref.watch(currentUserProvider);
  if (user == null) return localCount;
  try {
    return await ref
        .watch(wordRepositoryProvider)
        .fetchTodayNewWordCount(user.id);
  } catch (_) {
    return localCount;
  }
});

final dailyStudyStreakProvider =
    FutureProvider.autoDispose<DailyStreakSummary>((ref) async {
  final repository = DailyReviewRepository(DatabaseHelper());
  final user = ref.watch(currentUserProvider);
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

final wordGroupCountsProvider =
    FutureProvider.autoDispose<Map<String, int>>((ref) async {
  return ref.watch(vocabularyRepositoryProvider).getWordGroupCounts();
});

// Selected CEFR Level Provider (Learning ekranı için)
