/// Compares what the learner said with the sentence they were asked to say.
class PronunciationResult {
  const PronunciationResult(this.words);

  /// Every word of the target sentence, as written, and whether it was heard.
  final List<({String word, bool heard})> words;

  double get score =>
      words.isEmpty ? 0 : words.where((w) => w.heard).length / words.length;

  bool get passed => score >= .7;
}

const _contractions = <String, String>{
  "i'm": 'i am',
  "you're": 'you are',
  "we're": 'we are',
  "they're": 'they are',
  "it's": 'it is',
  "that's": 'that is',
  "what's": 'what is',
  "there's": 'there is',
  "here's": 'here is',
  "i'd": 'i would',
  "i'll": 'i will',
  "you'll": 'you will',
  "we'll": 'we will',
  "i've": 'i have',
  "can't": 'can not',
  "cannot": 'can not',
  "don't": 'do not',
  "doesn't": 'does not',
  "didn't": 'did not',
  "isn't": 'is not',
  "aren't": 'are not',
  "won't": 'will not',
  "let's": 'let us',
};

String _clean(String word) => word
    .toLowerCase()
    .replaceAll('’', "'")
    .replaceAll(RegExp(r"[^a-z0-9']"), '');

/// Splits a word into the tokens it is compared as ("I'm" -> i, am).
List<String> _tokens(String word) {
  final clean = _clean(word);
  if (clean.isEmpty) return const [];
  final expanded = _contractions[clean];
  if (expanded != null) return expanded.split(' ');
  return [clean.replaceAll("'", '')];
}

PronunciationResult comparePronunciation(String target, String spoken) {
  final targetWords =
      target.split(RegExp(r'\s+')).where((w) => _tokens(w).isNotEmpty).toList();
  // Flatten the target into tokens, remembering which word each belongs to.
  final targetTokens = <String>[];
  final owner = <int>[];
  for (var i = 0; i < targetWords.length; i++) {
    for (final token in _tokens(targetWords[i])) {
      targetTokens.add(token);
      owner.add(i);
    }
  }
  final spokenTokens = spoken.split(RegExp(r'\s+')).expand(_tokens).toList();

  // Longest common subsequence keeps word order but tolerates extra or
  // missing words in the recognizer's transcript.
  final n = targetTokens.length, m = spokenTokens.length;
  final table = List.generate(n + 1, (_) => List.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      table[i][j] = targetTokens[i] == spokenTokens[j]
          ? table[i + 1][j + 1] + 1
          : (table[i + 1][j] > table[i][j + 1]
              ? table[i + 1][j]
              : table[i][j + 1]);
    }
  }
  final matched = List.filled(n, false);
  var i = 0, j = 0;
  while (i < n && j < m) {
    if (targetTokens[i] == spokenTokens[j]) {
      matched[i] = true;
      i++;
      j++;
    } else if (table[i + 1][j] >= table[i][j + 1]) {
      i++;
    } else {
      j++;
    }
  }

  // A written word counts as heard only when all of its tokens were heard.
  final heard = List.filled(targetWords.length, true);
  for (var k = 0; k < n; k++) {
    if (!matched[k]) heard[owner[k]] = false;
  }
  return PronunciationResult([
    for (var k = 0; k < targetWords.length; k++)
      (word: targetWords[k], heard: heard[k]),
  ]);
}
