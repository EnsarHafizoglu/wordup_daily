import 'package:flutter_test/flutter_test.dart';
import 'package:wordup_daily/data/models/vocabulary_word.dart';
import 'package:wordup_daily/features/learning/study_session_plan.dart';

void main() {
  final dueA = _word('due-a', 'A1');
  final dueB = _word('due-b', 'A1');
  final unseenA = _word('new-a', 'A1');
  final unseenB = _word('new-b', 'A1');

  test(
      'the selected session matches the requested number and removes duplicates',
      () {
    final plan = StudySessionPlan.newWords(
      dueWords: [dueA, dueB, dueA],
      unseenWords: [dueB, unseenA, unseenB],
      requestedCount: 3,
    );

    expect(plan.words.map((word) => word.id), ['due-a', 'due-b', 'new-a']);
    expect(plan.wordCount, 3);
    expect(plan.dueWordCount, 2);
  });

  test('a short catalog yields the exact available session size', () {
    final plan = StudySessionPlan.newWords(
      dueWords: const [],
      unseenWords: [unseenA, unseenB],
      requestedCount: 10,
    );

    expect(plan.wordCount, 2);
    expect(plan.words.map((word) => word.id), ['new-a', 'new-b']);
  });

  test('fills the requested session from the level catalog without repeats',
      () {
    final plan = StudySessionPlan.newWords(
      dueWords: [dueA],
      unseenWords: [unseenA],
      fallbackWords: [dueA, dueB, unseenA, unseenB],
      requestedCount: 4,
    );

    expect(plan.words.map((word) => word.id), [
      'due-a',
      'new-a',
      'due-b',
      'new-b',
    ]);
    expect(plan.wordCount, 4);
    expect(plan.dueWordCount, 1);
  });

  test('a 15-word daily target selects 15 available level words', () {
    final catalog =
        List.generate(15, (index) => _word('level-word-$index', 'B2'));
    final plan = StudySessionPlan.newWords(
      dueWords: catalog.take(2),
      unseenWords: catalog.skip(2).take(9),
      fallbackWords: catalog,
      requestedCount: 15,
    );

    expect(plan.wordCount, 15);
    expect(plan.words.map((word) => word.id).toSet(), hasLength(15));
  });

  test('no words creates an empty plan and cannot start an empty session', () {
    final plan = StudySessionPlan.newWords(
      dueWords: const [],
      unseenWords: const [],
      requestedCount: 10,
    );

    expect(plan.wordCount, 0);
    expect(plan.words, isEmpty);
  });

  test('the plan never exceeds the supported session limit', () {
    final words = List.generate(30, (index) => _word('word-$index', 'A1'));
    final plan = StudySessionPlan.fromWords(words, requestedCount: 100);

    expect(plan.wordCount, 25);
  });
}

VocabularyWord _word(String id, String level) => VocabularyWord(
      id: id,
      word: id,
      meaningTr: 'anlam',
      exampleEn: 'example',
      exampleTr: 'örnek',
      pronunciation: null,
      partOfSpeech: 'noun',
      categoryId: 'test',
      categoryName: 'test',
      level: level,
      isFavorite: false,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
