import 'package:flutter_test/flutter_test.dart';
import 'package:wordup_daily/core/utils/study_word_match.dart';

void main() {
  test('matches a locally stored answer to the remote catalog by word text',
      () {
    expect(
      matchesTodayStudyWord(
        wordId: 'remote-water-id',
        word: 'Water',
        studiedWordIds: {'local-water-id'},
        studiedWordTexts: {'water'},
      ),
      isTrue,
    );
  });

  test('keeps ID matching and excludes unrelated words', () {
    expect(
      matchesTodayStudyWord(
        wordId: 'same-id',
        word: 'water',
        studiedWordIds: {'same-id'},
        studiedWordTexts: const {},
      ),
      isTrue,
    );
    expect(
      matchesTodayStudyWord(
        wordId: 'remote-tea-id',
        word: 'tea',
        studiedWordIds: {'local-water-id'},
        studiedWordTexts: {'water'},
      ),
      isFalse,
    );
  });
}
