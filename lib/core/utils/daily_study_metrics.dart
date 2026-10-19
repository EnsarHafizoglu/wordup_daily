class DailyStudyMetrics {
  const DailyStudyMetrics({
    required this.wordIds,
    required this.newWordIds,
  });

  final Set<String> wordIds;
  final Set<String> newWordIds;

  int get studiedWordCount => wordIds.length;
  int get newWordCount => newWordIds.length;

  static DailyStudyMetrics fromEvents(
    Iterable<Map<String, Object?>> events, {
    required String dateKey,
  }) {
    final wordIds = <String>{};
    final newWordIds = <String>{};
    for (final event in events) {
      if (event['study_date'] != dateKey) continue;
      final wordId = event['word_id'] as String?;
      if (wordId == null || wordId.isEmpty) continue;
      wordIds.add(wordId);
      final isNew = event['is_new'];
      if (isNew == true || isNew == 1) newWordIds.add(wordId);
    }
    return DailyStudyMetrics(
      wordIds: Set.unmodifiable(wordIds),
      newWordIds: Set.unmodifiable(newWordIds),
    );
  }

  Set<String> seenWordIds(Iterable<String> exposedWordIds) =>
      Set.unmodifiable({...wordIds, ...exposedWordIds});
}
