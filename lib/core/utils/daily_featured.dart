import '../../data/models/dialogue.dart';
import '../../data/models/learning_content_type.dart';
import '../../data/models/vocabulary_word.dart';
import 'cefr.dart';

class DailyFeaturedContent {
  final VocabularyWord? word;
  final VocabularyWord? fixedPhrase;
  final Dialogue? dialogue;

  const DailyFeaturedContent({
    this.word,
    this.fixedPhrase,
    this.dialogue,
  });
}

class DailyFeatured {
  static DailyFeaturedContent pick({
    required DateTime date,
    required String userLevel,
    required List<VocabularyWord> words,
    required List<Dialogue> dialogues,
  }) {
    final seed = date.year * 10000 + date.month * 100 + date.day;
    VocabularyWord? ofType(LearningContentType type) {
      final pool = words
          .where((word) =>
              word.contentType == type &&
              isLevelAtOrBelow(word.level, userLevel))
          .toList();
      if (pool.isEmpty) return null;
      return pool[seed % pool.length];
    }

    final dialoguePool = dialogues
        .where((item) => isLevelAtOrBelow(item.level, userLevel))
        .toList();
    return DailyFeaturedContent(
      word: ofType(LearningContentType.vocabulary),
      fixedPhrase: ofType(LearningContentType.collocation),
      dialogue: dialoguePool.isEmpty
          ? null
          : dialoguePool[(seed + 17) % dialoguePool.length],
    );
  }
}
