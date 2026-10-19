import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordup_daily/features/learning/answer_controls.dart';

void main() {
  testWidgets('both answers can be selected without revealing the meaning',
      (tester) async {
    var remembered = 0;
    var forgotten = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LearningAnswerControls(
          enabled: true,
          onRemembered: () => remembered++,
          onForgot: () => forgotten++,
        ),
      ),
    ));

    expect(find.text('Bildim'), findsOneWidget);
    expect(find.text('Bilemedim'), findsOneWidget);
    await tester.tap(find.text('Bildim'));
    await tester.tap(find.text('Bilemedim'));

    expect(remembered, 1);
    expect(forgotten, 1);
  });

  testWidgets('answer actions are disabled while a response is saving',
      (tester) async {
    var submissions = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LearningAnswerControls(
          enabled: false,
          onRemembered: () => submissions++,
          onForgot: () => submissions++,
        ),
      ),
    ));

    expect(tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
        isNull);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
    expect(submissions, 0);
  });
}
