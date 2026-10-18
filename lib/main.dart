import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app/router.dart';
import 'app/providers.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'database/database_helper.dart';
import 'data/repositories/vocabulary_repository.dart';
import 'data/repositories/word_repository.dart';
import 'data/repositories/daily_review_repository.dart';
import 'core/services/daily_word_widget_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');
  await Supabase.initialize(
    url: AppConstants.supabaseUrl,
    anonKey: AppConstants.supabaseAnonKey,
  );

  final databaseHelper = DatabaseHelper();
  await databaseHelper.db;
  final vocabularyRepository = VocabularyRepository(databaseHelper);
  await vocabularyRepository.initialize();
  final widgetWords = await vocabularyRepository.getWords();
  final prefs = await SharedPreferences.getInstance();
  final localProgress = await vocabularyRepository.getLocalProgress();
  final dailyGoal = prefs.getInt('daily_goal') ?? 10;
  final selectedLevel = prefs.getString('user_level') ?? 'A1';
  final dailyReviewRepository = DailyReviewRepository(databaseHelper);
  await dailyReviewRepository.syncWidgetExposures();
  await DailyWordWidgetService.mergeSeenWordIds(
    await dailyReviewRepository.getSeenWordIds(),
  );
  await DailyWordWidgetService.initialize(
    widgetWords,
    progress: localProgress,
    level: selectedLevel,
    dailyGoal: dailyGoal,
  );
  await dailyReviewRepository.syncWidgetProgress(dailyGoal: dailyGoal);

  // Onboarding tamamlanma durumunu başlangıçta oku
  final onboardingDone = prefs.getBool('onboarding_done') ?? false;
  final widgetSetupDone = prefs.getBool('widget_setup_done') ?? false;
  final learningPlanDone = prefs.getBool('learning_plan_done') ?? true;
  final hasStoredSession = Supabase.instance.client.auth.currentSession != null;
  var welcomeDone = prefs.getBool('welcome_completed') ?? false;
  if (hasStoredSession && !welcomeDone) {
    welcomeDone = true;
    await prefs.setBool('welcome_completed', true);
  }
  final savedThemeMode = prefs.getString('theme_mode') == 'dark'
      ? ThemeMode.dark
      : ThemeMode.light;

  runApp(
    ProviderScope(
      overrides: [
        // Senkron state olarak onboarding durumunu set et
        onboardingCompletedProvider.overrideWith((ref) => onboardingDone),
        widgetSetupCompletedProvider.overrideWith((ref) => widgetSetupDone),
        learningPlanCompletedProvider.overrideWith((ref) => learningPlanDone),
        welcomeCompletedProvider.overrideWith((ref) => welcomeDone),
        appThemeModeProvider.overrideWith((ref) => savedThemeMode),
      ],
      child: const WordUpApp(),
    ),
  );

  // Seed the widget immediately from the offline catalog, then replace it with
  // Supabase's complete active catalog when a connection is available.
  unawaited(() async {
    try {
      final client = Supabase.instance.client;
      final repo = VocabularyRepository(databaseHelper, client);
      final words = await repo.getWords();
      var progress = await repo.getLocalProgress();
      final user = client.auth.currentUser;
      if (user != null) {
        try {
          final remote = await WordRepository(client).fetchProgressMap(user.id);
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
        } catch (_) {}
      }
      await DailyWordWidgetService.refreshCatalog(
        words,
        progress: progress,
        level: selectedLevel,
        dailyGoal: dailyGoal,
      );
    } catch (_) {}
  }());
}

class WordUpApp extends ConsumerWidget {
  const WordUpApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(userProfileProvider, (_, next) {
      final profile = next.valueOrNull;
      if (profile == null) return;
      unawaited(() async {
        final dailyReviewRepository = DailyReviewRepository(DatabaseHelper());
        await dailyReviewRepository.syncWidgetExposures();
        var remoteGoalCompletedDates = <String>{};
        final user = ref.read(currentUserProvider);
        if (user != null) {
          try {
            remoteGoalCompletedDates = await ref
                .read(wordRepositoryProvider)
                .fetchGoalCompletedStudyDateKeys(user.id);
          } catch (_) {}
        }
        await dailyReviewRepository.syncWidgetProgress(
          dailyGoal: profile.dailyGoal,
          additionalGoalCompletedDateKeys: remoteGoalCompletedDates,
        );
        await DailyWordWidgetService.configure(
          level: profile.level,
          dailyGoal: profile.dailyGoal,
        );
      }());
    });
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(appThemeModeProvider);

    return MaterialApp.router(
      title: 'WordUp Daily',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
