import '../../data/models/dialogue.dart';
import '../../data/models/learning_content_type.dart';
import '../../data/models/vocabulary_word.dart';
import 'cefr.dart';

class DailyFeaturedContent {
  final VocabularyWord? word;
  final Dialogue? dialogue;
  final bool dialogueCompletedToday;

  const DailyFeaturedContent({
    this.word,
    this.dialogue,
    this.dialogueCompletedToday = false,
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
              word.categoryId != 'collocations' &&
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
      dialogue: dialoguePool.isEmpty
          ? null
          : dialoguePool[(seed + 17) % dialoguePool.length],
    );
  }
}
