import 'package:flutter_test/flutter_test.dart';
import 'package:wordup_daily/core/utils/pronunciation_match.dart';

void main() {
  test('ignores case and punctuation', () {
    final result = comparePronunciation(
        'A small coffee, please.', 'a small coffee please');
    expect(result.score, 1);
    expect(result.passed, isTrue);
  });

  test('marks missing words', () {
    final result =
        comparePronunciation('A small coffee, please.', 'coffee please');
    expect(result.words.map((w) => w.heard), [false, false, true, true]);
    expect(result.passed, isFalse);
  });

  test('treats contractions as their long form', () {
    expect(
        comparePronunciation("I'm fine, thanks.", 'I am fine thanks').score, 1);
    expect(comparePronunciation('I am fine.', "I'm fine").score, 1);
  });

  test('extra spoken words do not hurt the score', () {
    expect(
        comparePronunciation(
                'Two tickets, please.', 'uh two tickets please thank you')
            .score,
        1);
  });
}
