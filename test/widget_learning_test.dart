import 'package:flutter_test/flutter_test.dart';
import 'package:wordup_daily/core/services/widget_word_selector.dart';
import 'package:wordup_daily/core/utils/sm2_algorithm.dart';
import 'package:wordup_daily/data/models/vocabulary_word.dart';

void main() {
  final now = DateTime.utc(2026, 10, 15, 9);
  final words = [
    _word('new-a', 'A1', 'apple'),
    _word('new-b', 'A1', 'bright'),
    _word('due-review', 'A1', 'calm'),
    _word('future-review', 'A1', 'distant'),
    _word('other-level', 'B1', 'eloquent'),
  ];
  final progress = <String, Map<String, dynamic>>{
    'due-review': {
      'status': 'review',
      'next_review_at':
          now.subtract(const Duration(minutes: 1)).toIso8601String(),
      'last_reviewed_at':
          now.subtract(const Duration(days: 1)).toIso8601String(),
    },
    'future-review': {
      'status': 'learning',
      'next_review_at': now.add(const Duration(days: 2)).toIso8601String(),
    },
  };

  test('due retry words rank before new words at the chosen level', () {
    final ranked = WidgetWordSelector.rank(
      words: words,
      progress: progress,
      level: 'A1',
      mode: 'smart',
      studiedToday: 0,
      dailyGoal: 10,
      recentlyShownIds: const [],
      now: now,
    );

    expect(ranked.first.id, 'due-review');
    expect(ranked.any((word) => word.id == 'other-level'), isFalse);
  });

  test('app reopen keeps the selected word until its schedule is due', () {
    expect(
      WidgetWordSelector.shouldKeepCurrent(
        currentId: 'new-a',
        catalogIds: {'new-a', 'new-b'},
        nextChangeAt: now.add(const Duration(hours: 2)),
        now: now,
      ),
      isTrue,
    );
    expect(
      WidgetWordSelector.shouldKeepCurrent(
        currentId: 'new-a',
        catalogIds: {'new-a', 'new-b'},
        nextChangeAt: now.subtract(const Duration(seconds: 1)),
        now: now,
      ),
      isFalse,
    );
  });

  test('goal completion suppresses new words but preserves due reviews', () {
    final ranked = WidgetWordSelector.rank(
      words: words,
      progress: progress,
      level: 'A1',
      mode: 'smart',
      studiedToday: 10,
      dailyGoal: 10,
      recentlyShownIds: const [],
      now: now,
    );

    expect(ranked.map((word) => word.id), contains('due-review'));
    expect(ranked.map((word) => word.id), isNot(contains('new-a')));
    expect(ranked.map((word) => word.id), isNot(contains('new-b')));
  });

  test('the widget selection only reserves as many fresh words as remain', () {
    final ranked = WidgetWordSelector.rank(
      words: words,
      progress: progress,
      level: 'A1',
      mode: 'smart',
      studiedToday: 0,
      dailyGoal: 1,
      recentlyShownIds: const [],
      now: now,
    );

    expect(ranked.map((word) => word.id), contains('due-review'));
    expect(ranked.where((word) => !progress.containsKey(word.id)).length, 1);
  });

  test('an exposed untested word stays out of the never-seen group', () {
    final ranked = WidgetWordSelector.rank(
      words: words,
      progress: progress,
      level: 'A1',
      mode: 'smart',
      studiedToday: 0,
      dailyGoal: 1,
      recentlyShownIds: const [],
      previouslyExposedIds: {'new-a'},
      now: now,
    );

    expect(ranked.map((word) => word.id), contains('new-a'));
    expect(ranked.indexWhere((word) => word.id == 'new-a'),
        lessThan(ranked.indexWhere((word) => word.id == 'new-b')));
  });

  test('review mode prioritizes learning/review records and avoids new words',
      () {
    final ranked = WidgetWordSelector.rank(
      words: words,
      progress: progress,
      level: 'A1',
      mode: 'review',
      studiedToday: 0,
      dailyGoal: 20,
      recentlyShownIds: const [],
      now: now,
    );

    expect(ranked.map((word) => word.id), contains('due-review'));
    expect(ranked.map((word) => word.id), contains('future-review'));
    expect(ranked.map((word) => word.id), isNot(contains('new-a')));
  });

  test(
      'recent cards are skipped, with eligible cards reused when all are recent',
      () {
    final skipped = WidgetWordSelector.rank(
      words: words,
      progress: progress,
      level: 'A1',
      mode: 'smart',
      studiedToday: 0,
      dailyGoal: 10,
      recentlyShownIds: const ['due-review'],
      now: now,
    );
    expect(skipped.first.id, isNot('due-review'));

    final fallback = WidgetWordSelector.rank(
      words: [words[2]],
      progress: progress,
      level: 'A1',
      mode: 'review',
      studiedToday: 0,
      dailyGoal: 10,
      recentlyShownIds: const ['due-review'],
      now: now,
    );
    expect(fallback.map((word) => word.id), ['due-review']);
  });

  test('review intervals grow to 30 days and wrong is due immediately', () {
    var streak = 0;
    var correct = 0;
    var interval = 0;
    SM2Result? result;
    for (final expected in [3, 7, 14, 30, 30]) {
      result = SM2Algorithm.calculate(
        quality: 4,
        currentInterval: interval,
        currentEaseFactor: 2.5,
        correctCount: correct,
        incorrectCount: 0,
        currentStatus: 'learning',
        currentReviewStreak: streak,
        reviewedAt: now,
      );
      expect(result.intervalDays, expected);
      correct++;
      streak = result.reviewStreak;
      interval = result.intervalDays;
    }
    expect(result!.status, 'mastered');

    final forgotten = SM2Algorithm.calculate(
      quality: 1,
      currentInterval: interval,
      currentEaseFactor: 2.5,
      correctCount: correct,
      incorrectCount: 0,
      currentStatus: 'mastered',
      currentReviewStreak: streak,
      reviewedAt: now,
    );
    expect(forgotten.intervalDays, 0);
    expect(forgotten.nextReviewAt, now);
    expect(forgotten.reviewStreak, 0);
    expect(forgotten.status, 'review');
  });
}

VocabularyWord _word(String id, String level, String text) => VocabularyWord(
      id: id,
      word: text,
      meaningTr: 'anlam',
      exampleEn: 'example',
      exampleTr: 'örnek',
      pronunciation: null,
      partOfSpeech: 'adjective',
      categoryId: 'test',
      categoryName: 'test',
      level: level,
      isFavorite: false,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
