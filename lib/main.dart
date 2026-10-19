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
import 'core/services/memory_game_reminder_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');
  await Supabase.initialize(
    url: AppConstants.supabaseUrl,
    anonKey: AppConstants.supabaseAnonKey,
  );

  final prefs = await SharedPreferences.getInstance();
  final databaseHelper = DatabaseHelper();
  final dailyGoal = prefs.getInt('daily_goal') ?? 10;
  final selectedLevel = prefs.getString('user_level') ?? 'A1';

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

  // Keep database seeding and widget/network work off the first frame.
  unawaited(_initializeCatalogAndWidgets(
    databaseHelper: databaseHelper,
    dailyGoal: dailyGoal,
    selectedLevel: selectedLevel,
  ));
  unawaited(_initializeMemoryGameReminder(prefs, databaseHelper));
}

Future<void> _initializeMemoryGameReminder(
  SharedPreferences prefs,
  DatabaseHelper databaseHelper,
) async {
  final hour = prefs.getInt(MemoryGameReminderService.hourKey);
  final minute = prefs.getInt(MemoryGameReminderService.minuteKey);
  if (hour == null || minute == null) return;
  try {
    final playedToday =
        await DailyReviewRepository(databaseHelper).hasPlayedMemoryGameToday();
    await MemoryGameReminderService.scheduleDaily(
      hour: hour,
      minute: minute,
      completedToday: playedToday,
    );
  } catch (_) {
    // Reminder scheduling is optional; the app remains usable without it.
  }
}

Future<void> _initializeCatalogAndWidgets({
  required DatabaseHelper databaseHelper,
  required int dailyGoal,
  required String selectedLevel,
}) async {
  try {
    final localRepository = VocabularyRepository(databaseHelper);
    await localRepository.initialize();
    final localWords = await localRepository.getWords();
    final localProgress = await localRepository.getLocalProgress();
    final dailyReviewRepository = DailyReviewRepository(databaseHelper);
    await dailyReviewRepository.syncWidgetExposures();
    await DailyWordWidgetService.mergeSeenWordIds(
      await dailyReviewRepository.getSeenWordIds(),
    );
    await DailyWordWidgetService.initialize(
      localWords,
      progress: localProgress,
      level: selectedLevel,
      dailyGoal: dailyGoal,
    );
    await dailyReviewRepository.syncWidgetProgress(dailyGoal: dailyGoal);

    final client = Supabase.instance.client;
    final remoteRepository = VocabularyRepository(databaseHelper, client);
    final words = await remoteRepository.getWords();
    var progress = await remoteRepository.getLocalProgress();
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
        var studyCount = await dailyReviewRepository.getTodayNewWordCount();
        final user = ref.read(currentUserProvider);
        if (user != null) {
          try {
            final wordRepository = ref.read(wordRepositoryProvider);
            remoteGoalCompletedDates = await wordRepository
                .fetchGoalCompletedStudyDateKeys(user.id);
            studyCount =
                await wordRepository.fetchTodayNewWordCount(user.id);
          } catch (_) {}
        }
        await dailyReviewRepository.syncWidgetProgress(
          dailyGoal: profile.dailyGoal,
          additionalGoalCompletedDateKeys: remoteGoalCompletedDates,
          studyCountOverride: studyCount,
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
