// Ana sayfa, seri arkadaşı kartıyla birlikte telefonda kaydırmadan sığmalı.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordup_daily/app/providers.dart';
import 'package:wordup_daily/app/router.dart';
import 'package:wordup_daily/core/theme/app_theme.dart';
import 'package:wordup_daily/data/repositories/social_repository.dart';
import 'package:wordup_daily/features/home/home_screen.dart';

import 'fixtures.dart';

final _social = SocialSnapshot.fromJson({
  'invite_code': 'N3D5X2',
  'streak_freezes': 1,
  'buddies': [
    {
      'pair_id': 'p1',
      'status': 'active',
      'username': 'ayse',
      'display_name': 'Ayşe',
      'joint_streak': 6,
      'buddy_done_today': false,
    }
  ],
});

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(
          Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await loader.load();
  }

  await family('PlusJakartaSans', [
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'])
      'assets/fonts/PlusJakartaSans-$w.ttf'
  ]);
  await family('PlayfairDisplay', [
    for (final w in ['Medium', 'SemiBold', 'Bold', 'ExtraBold'])
      'assets/fonts/PlayfairDisplay-$w.ttf'
  ]);
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter';
  await family('MaterialIcons', [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
  ]);
}

Future<double> _overflow(WidgetTester tester, Size size, double dpr) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = dpr;
  tester.view.padding = FakeViewPadding(top: 33 * dpr, bottom: 16 * dpr);
  tester.view.viewPadding = FakeViewPadding(top: 33 * dpr, bottom: 16 * dpr);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...baseOverrides(),
      socialProvider.overrideWith((ref) async => _social),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: const MainShell(location: '/home', child: HomeScreen()),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 600));
  final state = tester.state<ScrollableState>(find
      .descendant(
          of: find.byType(HomeScreen), matching: find.byType(Scrollable))
      .first);
  final extent = state.position.maxScrollExtent;
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
  return extent;
}

void main() {
  setUpAll(_loadFonts);
  testWidgets('Redmi Note 10 Pro (1080x2400 @2.75)', (tester) async {
    expect(await _overflow(tester, const Size(1080, 2400), 2.75), 0);
  });
  testWidgets('Short phone or 3-button nav (800 dp)', (tester) async {
    expect(await _overflow(tester, const Size(1080, 2200), 2.75), 0);
  });
  testWidgets('iPhone 12-ish (1170x2532 @3)', (tester) async {
    expect(await _overflow(tester, const Size(1170, 2532), 3), 0);
  });
}
