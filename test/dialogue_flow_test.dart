import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wordup_daily/app/providers.dart';
import 'package:wordup_daily/core/services/speech_recognizer.dart';
import 'package:wordup_daily/core/theme/app_theme.dart';
import 'package:wordup_daily/data/models/dialogue.dart';
import 'package:wordup_daily/data/models/learning_unit.dart';
import 'package:wordup_daily/data/models/user_profile.dart';
import 'package:wordup_daily/data/models/vocabulary_word.dart';
import 'package:wordup_daily/features/learning/unit_word_chips.dart';
import 'package:wordup_daily/data/repositories/dialogue_repository.dart';
import 'package:wordup_daily/data/repositories/learning_path_repository.dart';
import 'package:wordup_daily/features/dialogues/dialogue_detail_screen.dart';
import 'package:wordup_daily/features/learning/learning_path_screen.dart';

LearningUnitStep _step(
  int no, {
  bool completed = false,
  bool unlocked = false,
  bool wordsUnlocked = false,
  int learned = 0,
}) =>
    LearningUnitStep(
      id: 'unit-$no',
      levelCode: 'A1',
      sequenceNo: no,
      dialogueId: '$no',
      titleEn: 'Dialogue $no',
      titleTr: 'Diyalog başlığı $no',
      category: 'Kafe',
      wordIds: const ['w1', 'w2'],
      learnedWordIds: {if (learned > 0) 'w1', if (learned > 1) 'w2'},
      wordsUnlocked: wordsUnlocked,
      wordsComplete: learned == 2,
      dialogueUnlocked: unlocked,
      dialogueCompleted: completed,
      hasDialogue: true,
    );

VocabularyWord _word(String id, String word, String meaning) => VocabularyWord(
      id: id,
      word: word,
      meaningTr: meaning,
      exampleEn: '',
      exampleTr: '',
      pronunciation: null,
      partOfSpeech: 'noun',
      categoryId: 'c',
      categoryName: 'c',
      level: 'A1',
      isFavorite: false,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

class _FakePathRepo implements LearningPathRepository {
  _FakePathRepo(this.steps);

  List<LearningUnitStep> steps;

  @override
  Future<LearningPathSnapshot> getPath({required String startLevel}) async =>
      LearningPathSnapshot(startLevel: startLevel, steps: steps);

  @override
  Future<({LearningUnitStep step, LearningUnitStep? next})?> stepForDialogue({
    required String dialogueId,
    required String startLevel,
  }) async {
    final index = steps.indexWhere((s) => s.dialogueId == dialogueId);
    if (index < 0) return null;
    return (
      step: steps[index],
      next: index + 1 < steps.length ? steps[index + 1] : null,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDialogueRepo implements DialogueRepository {
  final completed = <String>[];

  @override
  Future<Dialogue?> getDialogue(String id,
          {String maxLevel = 'A1', bool checkAccess = true}) async =>
      Dialogue(
        id: id,
        titleEn: 'Order a Coffee',
        titleTr: 'Kahve siparişi ver',
        scenario: 'Küçük bir kahve sipariş et.',
        level: 'A1',
        category: 'Kafe',
        lines: const [
          DialogueLine(
              speaker: 'Staff',
              textEn: 'Hi! What can I get you?',
              textTr: 'Merhaba! Ne alırsınız?'),
          DialogueLine(
              speaker: 'You',
              textEn: 'A small coffee, please.',
              textTr: 'Küçük bir kahve, lütfen.'),
        ],
      );

  @override
  Future<void> markCompleted(String id) async => completed.add(id);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRecognizer implements SpeechRecognizer {
  _FakeRecognizer({this.available = true});

  final bool available;
  static const says = 'a small coffee please';

  @override
  Future<bool> initialize() async => available;

  @override
  Future<void> listen({
    required void Function(String text) onPartial,
    required void Function(String? text) onDone,
  }) async {
    onPartial('a small');
    onDone(says);
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async {}
}

Widget _app(List<Override> overrides, String location) {
  final router = GoRouter(initialLocation: location, routes: [
    GoRoute(path: '/dialogues', builder: (_, __) => const LearningPathScreen()),
    GoRoute(
      path: '/dialogues/:id',
      builder: (_, state) =>
          DialogueDetailScreen(dialogueId: state.pathParameters['id']!),
    ),
    GoRoute(
        path: '/learn',
        builder: (_, state) => Scaffold(body: Text('learn ${state.uri}'))),
  ]);
  return ProviderScope(
    overrides: [
      userProfileProvider.overrideWith((ref) async => UserProfile(
            id: 'u',
            level: 'A1',
            dailyGoal: 10,
            createdAt: DateTime(2026),
            updatedAt: DateTime(2026),
          )),
      ...overrides,
    ],
    child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
  );
}

final spoken = <String>[];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'),
            (call) async {
      if (call.method == 'speak') spoken.add(call.arguments.toString());
      return 1;
    });
  });

  testWidgets('learning path shows the one thing to do next', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final steps = [
      _step(1,
          completed: true, unlocked: true, wordsUnlocked: true, learned: 2),
      _step(2, wordsUnlocked: true, learned: 1),
      _step(3),
    ];
    await tester.pumpWidget(_app([
      learningPathProvider.overrideWith((ref, level) async =>
          LearningPathSnapshot(startLevel: level, steps: steps)),
      wordsByIdsProvider.overrideWith((ref, ids) async => [
            _word('w1', 'coffee', 'kahve'),
            _word('w2', 'small', 'küçük'),
          ]),
    ], '/dialogues'));
    // The map has looping animations, so pump frames instead of settling.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('SEN BURADASIN'), findsOneWidget);
    expect(find.text('1 kelime öğren'), findsOneWidget);
    expect(find.text('Tamamlandı · tekrar oyna'), findsOneWidget);
    await tester.tap(find.text('1 kelime öğren'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('unitId=unit-2'), findsOneWidget);
  });

  testWidgets('dialogue: intro, conversation, speaking, result and next step',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final dialogues = _FakeDialogueRepo();
    final path = _FakePathRepo([
      _step(1, unlocked: true, wordsUnlocked: true, learned: 2),
      _step(2, wordsUnlocked: true),
    ]);
    await tester.pumpWidget(_app([
      learningPathRepositoryProvider.overrideWithValue(path),
      dialogueRepositoryProvider.overrideWithValue(dialogues),
      speechRecognizerProvider.overrideWithValue(_FakeRecognizer()),
      learningPathProvider
          .overrideWith((ref, level) => path.getPath(startLevel: level)),
    ], '/dialogues/1'));
    await tester.pumpAndSettle();

    expect(find.text('Diyaloğu başlat'), findsOneWidget);
    await tester.tap(find.text('Diyaloğu başlat'));
    await tester.pumpAndSettle();
    expect(find.text('Hi! What can I get you?'), findsOneWidget);
    expect(find.text('A small coffee, please.'), findsNothing);

    // Tapping the bubble translation toggle reveals its translation.
    await tester.tap(find.byIcon(Icons.translate_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Merhaba! Ne alırsınız?'), findsOneWidget);

    await tester.tap(find.text('Devam'));
    await tester.pumpAndSettle();
    expect(find.text('A small coffee, please.'), findsOneWidget);
    expect(find.text('Hi! What can I get you?'), findsOneWidget,
        reason: 'earlier lines stay visible');

    // Tapping an individual word in a dialogue bubble shows its Turkish meaning.
    await tester.tapAt(tester.getTopLeft(find.text('A small coffee, please.')) +
        const Offset(8, 10));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.close_rounded), findsAtLeastNWidgets(2));

    await tester.tap(find.text('Sesli tekrara geç'));
    await tester.pumpAndSettle();
    expect(find.text('CÜMLE 1 / 1'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Mükemmel! Her kelime anlaşıldı.'), findsOneWidget);
    // Any word of the sentence can be heard on its own.
    spoken.clear();
    await tester.tap(find.text('please.'));
    await tester.pumpAndSettle();
    expect(spoken, ['please']);

    // Step 2 becomes the next stop after completion.
    path.steps = [
      _step(1,
          completed: true, unlocked: true, wordsUnlocked: true, learned: 2),
      _step(2, wordsUnlocked: true),
    ];
    await tester.tap(find.text('Diyaloğu bitir'));
    await tester.pumpAndSettle();
    expect(dialogues.completed, ['1']);
    expect(find.text('1 / 1 cümle doğru'), findsOneWidget);
    expect(find.text('Sıradaki kelimeleri öğren'), findsOneWidget);
  });

  testWidgets('locked dialogue tells the learner what to do', (tester) async {
    final path = _FakePathRepo([_step(1, wordsUnlocked: true, learned: 1)]);
    await tester.pumpWidget(_app([
      learningPathRepositoryProvider.overrideWithValue(path),
      dialogueRepositoryProvider.overrideWithValue(_FakeDialogueRepo()),
    ], '/dialogues/1'));
    await tester.pumpAndSettle();
    expect(find.text('Önce kelimeleri öğren'), findsOneWidget);
    expect(find.text('Kelimeleri öğren'), findsOneWidget);
  });

  testWidgets('speaking step never blocks without a microphone',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final dialogues = _FakeDialogueRepo();
    final path = _FakePathRepo([
      _step(1, unlocked: true, wordsUnlocked: true, learned: 2),
    ]);
    await tester.pumpWidget(_app([
      learningPathRepositoryProvider.overrideWithValue(path),
      dialogueRepositoryProvider.overrideWithValue(dialogues),
      speechRecognizerProvider
          .overrideWithValue(_FakeRecognizer(available: false)),
      learningPathProvider
          .overrideWith((ref, level) => path.getPath(startLevel: level)),
    ], '/dialogues/1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Diyaloğu başlat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Devam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sesli tekrara geç'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Mikrofon kullanılamıyor'), findsOneWidget);
    await tester.tap(find.text('Adımı atla'));
    await tester.pumpAndSettle();
    expect(dialogues.completed, ['1']);
    expect(find.text('Atlandı'), findsOneWidget);
  });
}
