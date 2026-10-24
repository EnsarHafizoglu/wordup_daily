import '../../data/models/learning_content_type.dart';
import '../../data/models/vocabulary_word.dart';

enum StudyExerciseKind { flashcard, multipleChoice, fillBlank }

class StudyExercise {
  final StudyExerciseKind kind;
  final VocabularyWord word;
  final List<String> options;
  final String prompt;
  final String correctAnswer;

  const StudyExercise({
    required this.kind,
    required this.word,
    this.options = const [],
    required this.prompt,
    required this.correctAnswer,
  });

  static StudyExercise forWord({
    required VocabularyWord word,
    required int index,
    required List<VocabularyWord> pool,
  }) {
    final blank = _blankedExample(word);
    final wantsBlank = index % 3 == 2 && blank != null;
    final wantsChoice = index % 3 == 1 ||
        word.contentType == LearningContentType.phrasalVerb ||
        word.contentType == LearningContentType.idiom;
    if (wantsBlank) {
      return StudyExercise(
        kind: StudyExerciseKind.fillBlank,
        word: word,
        prompt: blank,
        correctAnswer: word.word,
        options: _options(
          correct: word.word,
          pool: pool.map((item) => item.word).toList(),
        ),
      );
    }
    if (wantsChoice) {
      return StudyExercise(
        kind: StudyExerciseKind.multipleChoice,
        word: word,
        prompt: '"${word.word}" ifadesinin Türkçe anlamı hangisi?',
        correctAnswer: word.meaningTr,
        options: _options(
          correct: word.meaningTr,
          pool: pool.map((item) => item.meaningTr).toList(),
        ),
      );
    }
    return StudyExercise(
      kind: StudyExerciseKind.flashcard,
      word: word,
      prompt: word.word,
      correctAnswer: word.meaningTr,
    );
  }

  static String? _blankedExample(VocabularyWord word) {
    final example = word.exampleEn.trim();
    if (example.isEmpty) return null;
    final pattern = RegExp(
      RegExp.escape(word.word),
      caseSensitive: false,
    );
    if (!pattern.hasMatch(example)) return null;
    return example.replaceFirst(pattern, '______');
  }

  static List<String> _options({
    required String correct,
    required List<String> pool,
  }) {
    final unique = <String>{};
    unique.add(correct);
    for (final item in pool) {
      if (unique.length >= 4) break;
      if (item.trim().isEmpty) continue;
      if (item.toLowerCase() == correct.toLowerCase()) continue;
      unique.add(item);
    }
    final options = unique.toList()..shuffle();
    return options;
  }
}
