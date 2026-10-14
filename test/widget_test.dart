// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:wordup_daily/main.dart';
import 'package:wordup_daily/app/router.dart';

void main() {
  testWidgets('WordUp app renders its router', (WidgetTester tester) async {
    final testRouter = GoRouter(
      initialLocation: '/test',
      routes: [
        GoRoute(
          path: '/test',
          builder: (context, state) => const Scaffold(
            body: Text('WordUp Daily test'),
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [routerProvider.overrideWith((ref) => testRouter)],
        child: const WordUpApp(),
      ),
    );

    expect(find.text('WordUp Daily test'), findsOneWidget);
  });
}
