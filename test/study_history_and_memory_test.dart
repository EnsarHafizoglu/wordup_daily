import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wordup_daily/app/providers.dart';
import 'package:wordup_daily/core/theme/app_theme.dart';
import 'package:wordup_daily/data/models/learning_content_type.dart';
import 'package:wordup_daily/data/models/vocabulary_word.dart';
import 'package:wordup_daily/data/repositories/daily_review_repository.dart';
import 'package:wordup_daily/data/repositories/social_repository.dart';
import 'package:wordup_daily/features/history/study_history_screen.dart';

VocabularyWord _testWord(String id, String word, String meaning) =>
    VocabularyWord(
      id: id,
      word: word,
      meaningTr: meaning,
      exampleEn: 'Example $word',
      exampleTr: 'Örnek $meaning',
      pronunciation: null,
      partOfSpeech: 'noun',
      categoryId: 'cat-1',
      categoryName: 'Genel',
      level: 'A1',
      contentType: LearningContentType.vocabulary,
      isFavorite: false,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

void main() {
  testWidgets('StudyHistoryScreen shows streak hero, calendar, and day preview',
      (tester) async {
    final today = DateTime.now();
    final todayKey = DailyReviewRepository.dateKey(today);
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final yesterdayKey = DailyReviewRepository.dateKey(yesterday);

    final dayData = StudyHistoryDayData(
      words: [
        DailyStudyHistoryItem(
          word: _testWord('w1', 'resilient', 'dayanıklı'),
          isNew: true,
          remembered: true,
        ),
      ],
      dialogues: const [],
      memoryGame: const MemoryGameCompletionSummary(
        correctPairs: 6,
        wrongAttempts: 1,
        durationSeconds: 42,
      ),
    );

    final router = GoRouter(
      initialLocation: '/history',
      routes: [
        GoRoute(
          path: '/history',
          builder: (context, state) => StudyHistoryScreen(initialDate: today),
        ),
        GoRoute(
          path: '/history/day',
          builder: (context, state) => StudyHistoryDayScreen(
            date: DateTime.tryParse(state.uri.queryParameters['date'] ?? '') ??
                today,
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studyHistoryOverviewProvider.overrideWith(
            (ref) async => StudyCalendarOverview(
              wordDates: {todayKey: 4},
              dialogueDates: {todayKey: 1},
            ),
          ),
          dailyStudyStreakProvider.overrideWith(
            (ref) async => DailyStreakSummary(
              count: 5,
              goalCompletedToday: true,
              lastStudyDate: today,
              studyDateKeys: {todayKey},
            ),
          ),
          socialProvider.overrideWith(
            (ref) async => SocialSnapshot(
              inviteCode: 'ABC123',
              streakFreezes: 2,
              freezesUsedNow: 0,
              freezeDays: {yesterdayKey},
              meDoneToday: true,
              invitedByName: null,
              inviteRewarded: false,
              canRedeemInvite: false,
              invitedCount: 0,
              invitedRewardedCount: 0,
              buddies: const [],
              nudges: const [],
            ),
          ),
          studyHistoryDayProvider.overrideWith(
            (ref, key) async => dayData,
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Çalışma geçmişim'), findsOneWidget);
    expect(find.text('5 gün'), findsOneWidget);
    expect(find.text('Durak tamamlandı'), findsOneWidget);
    expect(find.text('Seri koruyucu'), findsAtLeastNWidgets(1));
    expect(find.text('resilient'), findsOneWidget);
    expect(find.text('Hafıza oyunu · 6 eşleşme'), findsOneWidget);

    await tester.ensureVisible(find.text('Detayı gör'));
    await tester.tap(find.text('Detayı gör'));
    await tester.pumpAndSettle();

    expect(find.text('GÜNLÜK ÇALIŞMA KAYDI'), findsOneWidget);
    expect(find.text('1 kelime çalışıldı'), findsOneWidget);
    expect(find.text('resilient'), findsOneWidget);
    expect(find.text('Bildin'), findsOneWidget);
  });
}
