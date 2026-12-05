// lib/features/auth/account_setup.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/services/stop_widget_service.dart';
import '../../data/models/user_profile.dart';
import '../../database/database_helper.dart';
import '../../data/repositories/daily_review_repository.dart';
import '../../data/repositories/dialogue_repository.dart';

/// Bu cihazda başka bir hesabın verisi varsa widget verisini temizler ve
/// etkin hesabı kaydeder.
Future<void> _switchActiveAccount(SharedPreferences prefs, String id) async {
  if (prefs.getString('active_data_account_id') == id) return;
  try {
    await StopWidgetService.clear();
  } catch (_) {
    // Widget depolaması isteğe bağlı; girişi engellememeli.
  }
  await DialogueRepository.clearDeviceProgress(prefs);
  await prefs.setString('active_data_account_id', id);
}

/// Yeni hesap: yerel durumu sıfırlar ve kurulum akışını (öğrenme planı,
/// seviye, widget) açar.
Future<void> prepareNewAccount(WidgetRef ref, UserProfile profile) async {
  final prefs = await SharedPreferences.getInstance();
  await _switchActiveAccount(prefs, profile.id);
  await prefs.setInt('daily_goal', profile.dailyGoal);
  await prefs.setString('user_level', profile.level);
  await prefs.setBool('welcome_completed', true);
  await prefs.setBool('learning_plan_done', false);
  await prefs.setBool('onboarding_done', false);
  await prefs.setBool('widget_setup_done', false);
  ref.read(welcomeCompletedProvider.notifier).state = true;
  ref.read(learningPlanCompletedProvider.notifier).state = false;
  ref.read(onboardingCompletedProvider.notifier).state = false;
  ref.read(widgetSetupCompletedProvider.notifier).state = false;
  ref.invalidate(userProfileProvider);
}

/// Google/Apple ile geri dönen kullanıcı: kurulum adımları atlanır, sunucudaki
/// ilerleme bu cihaza indirilir.
Future<void> restoreReturningAccount(
    WidgetRef ref, UserProfile profile) async {
  final prefs = await SharedPreferences.getInstance();
  await _switchActiveAccount(prefs, profile.id);
  await prefs.setInt('daily_goal', profile.dailyGoal);
  await prefs.setString('user_level', profile.level);
  await prefs.setBool('welcome_completed', true);
  await prefs.setBool('learning_plan_done', true);
  await prefs.setBool('onboarding_done', true);
  await prefs.setBool('widget_setup_done', true);
  try {
    await ref.read(vocabularyRepositoryProvider).restoreAccountProgress(
          userId: profile.id,
          wordRepository: ref.read(wordRepositoryProvider),
          dailyReviewRepository: DailyReviewRepository(DatabaseHelper()),
        );
  } catch (_) {
    // İlerleme indirilemese de giriş tamamlanır; uygulama sonra eşitler.
  }
  ref.read(welcomeCompletedProvider.notifier).state = true;
  ref.read(learningPlanCompletedProvider.notifier).state = true;
  ref.read(onboardingCompletedProvider.notifier).state = true;
  ref.read(widgetSetupCompletedProvider.notifier).state = true;
  ref.invalidate(userProfileProvider);
  ref.invalidate(userStatsProvider);
  ref.invalidate(dailyStudyStreakProvider);
  ref.invalidate(learningPathProvider(profile.level));
}
