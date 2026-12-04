import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordup_daily/app/providers.dart';
import 'package:wordup_daily/core/theme/app_theme.dart';
import 'package:wordup_daily/core/utils/dialogue_word_lookup.dart';
import 'package:wordup_daily/data/models/learning_content_type.dart';
import 'package:wordup_daily/data/models/user_profile.dart';
import 'package:wordup_daily/data/models/vocabulary_word.dart';
import 'package:wordup_daily/data/repositories/vocabulary_repository.dart';
import 'package:wordup_daily/features/vocabulary/vocabulary_screen.dart';

class _FakeVocabRepo implements VocabularyRepository {
  _FakeVocabRepo(this.words);

  final List<VocabularyWord> words;

  @override
  Future<List<VocabularyWord>> getWordsForGroup(
    String group, {
    String search = '',
    LearningContentType? contentType,
    String? maxLevel,
    Set<String>? allowedWordIds,
    Set<String>? pathWordIds,
  }) async =>
      words;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('tokenizeDialogueText preserves exact text and extracts clean words',
      () {
    const sample = 'Hi! I’d like "still" water, please.';
    final tokens = tokenizeDialogueText(sample);
    expect(tokens.map((t) => t.raw).join(), sample);

    final words = tokens.where((t) => t.isWord).map((t) => t.core).toList();
    expect(words, ['Hi', 'I’d', 'like', 'still', 'water', 'please']);
  });

  test('lookupCoreDialogueWord resolves contractions and inflected forms', () {
    expect(lookupCoreDialogueWord('Hi')?.meaningTr, contains('merhaba'));
    expect(lookupCoreDialogueWord('I’d')?.meaningTr, contains('isterdim'));
    expect(lookupCoreDialogueWord('taken')?.meaningTr, contains('almak'));
    expect(lookupCoreDialogueWord('waiting')?.meaningTr, contains('beklemek'));
  });

  testWidgets('VocabularyScreen list card plays word audio directly',
      (tester) async {
    final spoken = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'),
            (call) async {
      if (call.method == 'speak') spoken.add(call.arguments.toString());
      return 1;
    });

    final sampleWord = VocabularyWord(
      id: 'w1',
      word: 'resilient',
      meaningTr: 'dayanıklı',
      exampleEn: 'She is resilient.',
      exampleTr: 'O dayanıklıdır.',
      pronunciation: '/rɪˈzɪl.jənt/',
      partOfSpeech: 'sıfat',
      categoryId: 'adj',
      categoryName: 'Sıfatlar',
      level: 'B2',
      isFavorite: false,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vocabularyRepositoryProvider
              .overrideWithValue(_FakeVocabRepo([sampleWord])),
          userProfileProvider.overrideWith((ref) async => UserProfile(
                id: 'u',
                level: 'B2',
                dailyGoal: 10,
                createdAt: DateTime(2026),
                updatedAt: DateTime(2026),
              )),
          reachedPathWordIdsProvider.overrideWith((ref) async => null),
          wordGroupCountsProvider
              .overrideWith((ref) async => {'daily': 1, 'review': 0}),
          todayStudyWordsRevisionProvider.overrideWith((ref) => 0),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const VocabularyScreen(initialGroup: 'daily'),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('resilient'), findsOneWidget);
    final speakerButton = find.byIcon(Icons.volume_up_rounded);
    expect(speakerButton, findsOneWidget);

    await tester.tap(speakerButton);
    await tester.pumpAndSettle();

    expect(spoken, ['resilient']);
    // Detail sheet should NOT have opened when tapping the speaker button.
    expect(find.text('Bu içeriği çalış'), findsNothing);
  });
}
