import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wordup_daily/app/providers.dart';
import 'package:wordup_daily/data/models/learning_unit.dart';
import 'package:wordup_daily/data/models/user_profile.dart';
import 'package:wordup_daily/data/repositories/daily_review_repository.dart';
import 'package:wordup_daily/features/learning/study_session_plan.dart';

final profile = UserProfile(
  id: 'u1',
  username: 'ensar',
  displayName: 'Ensar',
  level: 'B1',
  dailyGoal: 10,
  createdAt: DateTime(2026, 11, 1),
  updatedAt: DateTime(2026, 12, 1),
);

LearningUnitStep step(int n,
        {int learned = 0,
        bool done = false,
        bool unlocked = true,
        String title = 'Kafede sipariş'}) =>
    LearningUnitStep(
      id: 'unit-$n',
      levelCode: 'B1',
      sequenceNo: n,
      dialogueId: 'd$n',
      titleEn: '',
      titleTr: title,
      wordIds: List.generate(6, (i) => 'w$n-$i'),
      learnedWordIds: {for (var i = 0; i < learned; i++) 'w$n-$i'},
      wordsUnlocked: unlocked,
      wordsComplete: learned >= 6,
      dialogueUnlocked: learned >= 6,
      dialogueCompleted: done,
      hasDialogue: true,
    );

final path = LearningPathSnapshot(startLevel: 'B1', steps: [
  step(1, learned: 6, done: true, title: 'Havalimanında'),
  step(2, learned: 6, done: true, title: 'Otele giriş'),
  step(3, learned: 4, title: 'Kafede sipariş'),
  step(4, unlocked: false, title: 'Yol tarifi'),
  step(5, unlocked: false, title: 'Alışveriş'),
]);

List<Override> baseOverrides() {
  final now = DateTime.now();
  final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
  return [
    userProfileProvider.overrideWith((ref) async => profile),
    dailyStudyStreakProvider.overrideWith((ref) async => DailyStreakSummary(
          count: 3,
          goalCompletedToday: false,
          lastStudyDate: monday,
          studyDateKeys: {
            for (var i = 0; i < 3 && i < now.weekday - 1; i++)
              DailyReviewRepository.dateKey(monday.add(Duration(days: i)))
          },
        )),
    learningPathProvider.overrideWith((ref, level) async => path),
    todayDialogueCountProvider.overrideWith((ref) async => 0),
    dailyVocabularySessionPlanProvider.overrideWith((ref) async =>
        StudySessionPlan.newWords(
            dueWords: const [], unseenWords: const [], requestedCount: 10)),
  ];
}
