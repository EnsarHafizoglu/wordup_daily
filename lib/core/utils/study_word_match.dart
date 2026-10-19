String studyWordKey(String word) => word.trim().toLowerCase();

bool matchesTodayStudyWord({
  required String wordId,
  required String word,
  required Set<String> studiedWordIds,
  required Set<String> studiedWordTexts,
}) {
  if (studiedWordIds.contains(wordId)) return true;
  final key = studyWordKey(word);
  return studiedWordTexts
      .any((studiedWord) => studyWordKey(studiedWord) == key);
}
