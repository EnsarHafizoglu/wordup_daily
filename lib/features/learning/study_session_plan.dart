import '../../data/models/vocabulary_word.dart';

class StudySessionPlan {
  StudySessionPlan._({
    required this.words,
    required this.dueWordCount,
    required this.availableDueWordCount,
  });

  final List<VocabularyWord> words;
  final int dueWordCount;
  final int availableDueWordCount;

  int get wordCount => words.length;

  factory StudySessionPlan.newWords({
    required Iterable<VocabularyWord> dueWords,
    required Iterable<VocabularyWord> unseenWords,
    Iterable<VocabularyWord> fallbackWords = const [],
    required int requestedCount,
  }) {
    final due = _uniqueWords(dueWords);
    final preferred = _uniqueWords([...due, ...unseenWords]);
    final preferredIds = preferred.map((word) => word.id).toSet();
    final candidates = [
      ...preferred,
      ..._uniqueWords(fallbackWords)
          .where((word) => !preferredIds.contains(word.id)),
    ];
    final safeLimit = requestedCount.clamp(0, 25).toInt();
    final selected = candidates.take(safeLimit).toList(growable: false);
    final selectedIds = selected.map((word) => word.id).toSet();
    return StudySessionPlan._(
      words: selected,
      dueWordCount: due.where((word) => selectedIds.contains(word.id)).length,
      availableDueWordCount: due.length,
    );
  }

  factory StudySessionPlan.fromWords(
    Iterable<VocabularyWord> words, {
    required int requestedCount,
  }) {
    return StudySessionPlan.newWords(
      dueWords: const [],
      unseenWords: words,
      requestedCount: requestedCount,
    );
  }

  static List<VocabularyWord> _uniqueWords(Iterable<VocabularyWord> words) {
    final seen = <String>{};
    return words
        .where((word) => word.id.isNotEmpty && seen.add(word.id))
        .toList(growable: false);
  }
}
