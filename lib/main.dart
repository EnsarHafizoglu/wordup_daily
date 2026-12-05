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
import 'features/auth/social_auth.dart';
import 'features/splash/intro_splash.dart';
import 'database/database_helper.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/dialogue_repository.dart';
import 'data/repositories/vocabulary_repository.dart';
import 'data/repositories/word_repository.dart';
import 'data/repositories/daily_review_repository.dart';
import 'core/services/stop_widget_service.dart';
import 'core/services/memory_game_reminder_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');
  await Supabase.initialize(
    url: AppConstants.supabaseUrl,
    publishableKey: AppConstants.supabaseAnonKey,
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
  // Yeni aydınlık tasarımla birlikte açık tema varsayılan. Eski 'theme_mode'
  // anahtarı koyu varsayılanı taşıdığı için yalnızca kullanıcının yeni
  // tasarımda bilinçli olarak seçtiği tema dikkate alınır.
  final savedThemeMode = prefs.getString('theme_mode_v2') == 'dark'
      ? ThemeMode.dark
      : ThemeMode.light;
  // Widget'lar uygulamanın temasını izler; Android tarafı kapalıyken de
  // doğru renkte çizilsin diye tema her açılışta yazılır.
  unawaited(StopWidgetService.updateThemeMode(
    savedThemeMode == ThemeMode.dark ? 'dark' : 'light',
  ).catchError((Object _) {}));
  unawaited(StopWidgetService.removeLegacyData().catchError((Object _) {}));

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
  final isEnabled = prefs.getBool(MemoryGameReminderService.enabledKey) ??
      (hour != null && minute != null);
  if (!isEnabled || hour == null || minute == null) return;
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
    final client = Supabase.instance.client;
    final prefs = await SharedPreferences.getInstance();
    var activeDailyGoal = dailyGoal;
    var activeLevel = selectedLevel;
    final user = client.auth.currentUser;
    // Eski sürümler diyalog ilerlemesini hesaptan bağımsız tutuyordu; bir
    // kez temizlenir, ilerleme hesaptan yeniden okunur.
    if (prefs.getBool('device_progress_scoped_v1') != true) {
      await DialogueRepository.clearDeviceProgress(prefs);
      await prefs.setBool('device_progress_scoped_v1', true);
    }
    if (user != null) {
      if (prefs.getString('active_data_account_id') != user.id) {
        try {
          await StopWidgetService.clear();
        } catch (_) {}
        await DialogueRepository.clearDeviceProgress(prefs);
        await prefs.setString('active_data_account_id', user.id);
      }
      try {
        final profile = await client
            .from('profiles')
            .select('daily_goal,level')
            .eq('id', user.id)
            .maybeSingle();
        if (profile != null) {
          activeDailyGoal = (profile['daily_goal'] as num?)?.toInt() ?? 10;
          activeLevel = profile['level'] as String? ?? 'A1';
          await prefs.setInt('daily_goal', activeDailyGoal);
          await prefs.setString('user_level', activeLevel);
        }
      } catch (_) {}
    }

    final repository = VocabularyRepository(databaseHelper, client);
    await repository.initialize();
    final wordRepository = WordRepository(client);
    final dailyReviewRepository = DailyReviewRepository(databaseHelper);
    if (user != null) {
      try {
        await repository.restoreAccountProgress(
          userId: user.id,
          wordRepository: wordRepository,
          dailyReviewRepository: dailyReviewRepository,
        );
      } catch (_) {}
    }
  } catch (_) {}
}

class WordUpApp extends ConsumerWidget {
  const WordUpApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Ana ekran widget'larını günün durağıyla güncel tutar.
    ref.listen(stopWidgetSyncProvider, (_, __) {});
    // Tarayıcıda Google/Apple bağlandıktan sonra uygulamaya dönüldüğünde.
    ref.listen(authStateProvider, (_, next) {
      // Tarayıcıda bağlanmak istenen hesap başka bir Wordrive hesabına ait.
      final error = next.error;
      if (awaitingBrowserLink &&
          error is AuthException &&
          AuthRepository.isIdentityInUse(error)) {
        awaitingBrowserLink = false;
        rootMessengerKey.currentState?.showSnackBar(const SnackBar(
          content: Text('Bu hesap başka bir Wordrive hesabına bağlı. Önce o '
              'hesaba girip "Hesabımı sil" ile kapatman gerekir.'),
        ));
        return;
      }
      final state = next.valueOrNull;
      if (state?.event != AuthChangeEvent.userUpdated) return;
      final user = state?.session?.user;
      if (user == null || user.isAnonymous) return;
      if (!awaitingBrowserLink) return;
      awaitingBrowserLink = false;
      ref.invalidate(userProfileProvider);
      ref.invalidate(currentUserProvider);
      final both = (user.identities ?? const []).length > 1;
      rootMessengerKey.currentState?.showSnackBar(SnackBar(
        content: Text(both
            ? 'Bağlandı. Artık iki yolla da aynı hesaba girersin.'
            : 'Hesabın korunuyor. Telefon değişse de ilerlemen seninle.'),
      ));
    });
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(appThemeModeProvider);

    return MaterialApp.router(
      title: 'Wordrive',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
      scaffoldMessengerKey: rootMessengerKey,
      // Açılışta siyah-altın tanıtım, ardından uygulamaya yavaş geçiş.
      builder: (context, child) =>
          IntroSplash(child: child ?? const SizedBox.shrink()),
    );
  }
}
