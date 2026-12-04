import 'package:flutter_test/flutter_test.dart';
import 'package:wordup_daily/data/models/learning_unit.dart';

LearningUnitStep _step(
  int no, {
  bool completed = false,
  bool waits = false,
}) =>
    LearningUnitStep(
      id: 'u$no',
      levelCode: 'A2',
      sequenceNo: no,
      dialogueId: 'd$no',
      titleEn: 'Stop $no',
      titleTr: '',
      wordIds: ['w${no}a', 'w${no}b'],
      learnedWordIds: const {},
      wordsUnlocked: !waits,
      wordsComplete: completed,
      dialogueUnlocked: completed,
      dialogueCompleted: completed,
      hasDialogue: true,
      waitsForTomorrow: waits,
    );

void main() {
  test('widgets show the open stop while it is in progress', () {
    final path = LearningPathSnapshot(
      startLevel: 'A2',
      steps: [_step(1, completed: true), _step(2), _step(3)],
    );
    expect(path.widgetStops.today?.id, 'u2');
    expect(path.widgetStops.tomorrow, isNull);
  });

  test('after today\'s stop is finished, widgets keep it and know tomorrow',
      () {
    final path = LearningPathSnapshot(
      startLevel: 'A2',
      steps: [_step(1, completed: true), _step(2, waits: true), _step(3)],
    );
    expect(path.widgetStops.today?.id, 'u1');
    expect(path.widgetStops.tomorrow?.id, 'u2');
  });

  test('a finished path keeps repeating the last stop', () {
    final path = LearningPathSnapshot(
      startLevel: 'A2',
      steps: [_step(1, completed: true), _step(2, completed: true)],
    );
    expect(path.widgetStops.today?.id, 'u2');
  });
}
