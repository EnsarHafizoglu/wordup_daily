// lib/app/providers.dart
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/word_repository.dart';
import '../data/repositories/vocabulary_repository.dart';
import '../data/repositories/dialogue_repository.dart';
import '../data/repositories/learning_path_repository.dart';
import '../data/models/user_profile.dart';
import '../data/models/learning_unit.dart';
import '../data/models/learning_content_type.dart';
import '../data/models/vocabulary_word.dart';
import '../core/services/stop_widget_service.dart';
import '../database/database_helper.dart';
import '../data/repositories/daily_review_repository.dart';
import '../data/repositories/social_repository.dart';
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

/// The streak counts days on which the day's stop was finished: a learning
/// path dialogue completed for the first time.
final dailyStudyStreakProvider =
    FutureProvider<DailyStreakSummary>((ref) async {
  ref.watch(currentUserProvider);
  final counts = await ref
      .watch(dialogueRepositoryProvider)
      .getCompletedDialogueDateCounts();
  // Days saved by a streak freeze keep the streak alive.
  final freezeDays =
      ref.watch(socialProvider).valueOrNull?.freezeDays ?? const <String>{};
  final days = {...counts.keys, ...freezeDays};
  return DailyReviewRepository.streakFromDays(
    days,
    studyDateKeys: counts.keys.toSet(),
  );
});

final socialRepositoryProvider = Provider<SocialRepository>((ref) {
  return SocialRepository(ref.watch(supabaseClientProvider));
});

/// Streak buddies, nudges, the invite code and streak freezes. Opening it
/// also spends streak freezes on missed days when that keeps the streak.
final socialProvider = FutureProvider<SocialSnapshot?>((ref) async {
  final user = ref.watch(currentUserProvider) ??
      ref.watch(supabaseClientProvider).auth.currentUser;
  if (user == null) return null;
  final repository = ref.watch(socialRepositoryProvider);
  try {
    var snapshot = await repository.fetch();
    // A code from an invite link is used once the account exists.
    final pendingCode = await SocialRepository.pendingInvite();
    if (pendingCode != null) {
      if (snapshot.canRedeemInvite) {
        try {
          await repository.redeemInvite(pendingCode);
          snapshot = await repository.fetch();
        } on SocialException catch (error) {
          debugPrint('Invite code was not used: $error');
        }
      } else {
        await SocialRepository.clearPendingInvite();
      }
    }
    return snapshot;
  } catch (error) {
    debugPrint('Social data could not be loaded: $error');
    return null;
  }
});

final wordGroupCountsProvider = FutureProvider<Map<String, int>>((ref) async {
  final level = ref.watch(userProfileProvider).valueOrNull?.level;
  final pathWordIds = await ref.watch(reachedPathWordIdsProvider.future);
  final repository = ref.watch(vocabularyRepositoryProvider);
  final counts = await repository.getWordGroupCounts(
    contentType: LearningContentType.vocabulary,
    maxLevel: level,
    pathWordIds: pathWordIds,
  );
  // The review tab shows exactly the list the review session studies.
  final review = await ref.watch(reviewWordsProvider.future);
  return {...counts, 'review': review.length};
});

/// Words of the path stops the learner has reached: stops that are open or
/// finished. A word studied outside the path (for a B2 learner, a C1 word
/// from a later stop) is left out. Today's words and
/// reviews come only from these, so words of other levels never mix in.
/// Null when there is no account (the path needs one).
final reachedPathWordIdsProvider = FutureProvider<Set<String>?>((ref) async {
  final profile = await ref.watch(userProfileProvider.future);
  final path =
      await ref.watch(learningPathProvider(profile?.level ?? 'A1').future);
  if (path.requiresSignIn) return null;
  return {
    for (final step in path.steps)
      if (step.wordsUnlocked || step.dialogueCompleted) ...step.wordIds,
  };
});

/// The one list of words waiting for review. The home card, the learning
/// screens and the review session all read it, so the count shown is the
/// number of words the session asks.
final reviewWordsProvider =
    FutureProvider<List<VocabularyWord>>((ref) async {
  ref.watch(todayStudyWordsRevisionProvider);
  final pathWordIds = await ref.watch(reachedPathWordIdsProvider.future);
  final level = (await ref.watch(userProfileProvider.future))?.level;
  final words = await ref.watch(vocabularyRepositoryProvider).getWordsForGroup(
        'review',
        contentType: LearningContentType.vocabulary,
        // Path stops already fix the levels; without an account, stay at or
        // below the learner's level.
        maxLevel: pathWordIds == null ? level : null,
        pathWordIds: pathWordIds,
      );
  return List.unmodifiable(words);
});

/// The home screen and the learning lobby share the same due-first daily plan.
final dailyVocabularySessionPlanProvider =
    FutureProvider.autoDispose<StudySessionPlan>((ref) async {
  ref.cacheFor(const Duration(minutes: 5));
  ref.watch(todayStudyWordsRevisionProvider);
  final profile = ref.watch(userProfileProvider).valueOrNull;
  final level = profile?.level ?? 'A1';
  // Extra practice comes in short sessions; there is no daily word target.
  const requestedCount = 10;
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
  // Due words come from the same review list the home card counts.
  final reviewIds = {
    for (final word in await ref.watch(reviewWordsProvider.future)) word.id,
  };
  return StudySessionPlan.newWords(
    dueWords: results[0].where((word) => reviewIds.contains(word.id)),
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

// Kept alive so the home plan and the dialogue tab show the path instantly;
// it is refreshed whenever a word is studied or a dialogue is finished.
final learningPathProvider =
    FutureProvider.family<LearningPathSnapshot, String>((ref, startLevel) {
  ref.watch(todayStudyWordsRevisionProvider);
  return ref
      .watch(learningPathRepositoryProvider)
      .getPath(startLevel: startLevel);
});

/// Keeps the home-screen widgets on today's stop. It re-runs whenever the
/// learning path changes (a word learned, a dialogue finished) and writes only
/// that stop's words, plus tomorrow's stop once today's is finished.
final stopWidgetSyncProvider = FutureProvider<void>((ref) async {
  final user = ref.watch(currentUserProvider) ??
      ref.watch(supabaseClientProvider).auth.currentUser;
  try {
    if (user == null) {
      await StopWidgetService.clear();
      return;
    }
    final profile = await ref.watch(userProfileProvider.future);
    final path =
        await ref.watch(learningPathProvider(profile?.level ?? 'A1').future);
    if (path.requiresSignIn) return;
    final stops = path.widgetStops;
    final ids = <String>{
      ...?stops.today?.wordIds,
      ...?stops.tomorrow?.wordIds,
    }.toList();
    final words = ids.isEmpty
        ? const <VocabularyWord>[]
        : await ref.read(vocabularyRepositoryProvider).getWordsByIds(ids);
    await StopWidgetService.publish(
      today: stops.today,
      todayWords: words,
      next: stops.tomorrow,
      nextWords: words,
    );
  } catch (error) {
    // The widget is optional; the app must keep working without it.
    debugPrint('Home-screen widget update failed: $error');
  }
});

final dialogueRepositoryProvider = Provider<DialogueRepository>((ref) {
  return DialogueRepository(
    ref.watch(supabaseClientProvider),
    ref.watch(learningPathRepositoryProvider),
  );
});

/// Dialogues finished for the first time today. Read from the device so the
/// home plan shows it immediately, without waiting for the network.
final todayDialogueCountProvider = FutureProvider<int>((ref) {
  return ref.watch(dialogueRepositoryProvider).completedTodayCount();
});

/// Refreshes the vocabulary list after a study answer is saved locally.
final todayStudyWordsRevisionProvider = StateProvider<int>((ref) => 0);

// Selected CEFR Level Provider (Learning ekranı için)

/// Keeps an autoDispose provider's data for [duration] after the last screen
/// stops listening. Switching tabs back and forth then shows the data at once
/// instead of downloading it again; any study answer still refreshes it via
/// [todayStudyWordsRevisionProvider].
extension CacheForExtension on Ref {
  void cacheFor(Duration duration) {
    final link = keepAlive();
    Timer? timer;
    onCancel(() => timer = Timer(duration, link.close));
    onResume(() => timer?.cancel());
    onDispose(() => timer?.cancel());
  }
}
