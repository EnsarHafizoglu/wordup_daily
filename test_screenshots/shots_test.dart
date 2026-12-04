// Tasarım önizlemeleri için ekran görüntüsü üretir (CI'da çalışmaz).
// Çalıştırma: flutter test test_screenshots --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordup_daily/app/providers.dart';
import 'package:wordup_daily/app/router.dart';
import 'package:wordup_daily/core/theme/app_theme.dart';
import 'package:wordup_daily/core/widgets/premium.dart';
import 'package:wordup_daily/data/models/learning_unit.dart';
import 'package:wordup_daily/data/models/user_profile.dart';
import 'package:wordup_daily/data/repositories/daily_review_repository.dart';
import 'package:wordup_daily/features/home/home_screen.dart';
import 'package:wordup_daily/features/learning/learning_path_screen.dart';
import 'package:wordup_daily/features/onboarding/welcome_screen.dart';
import 'package:wordup_daily/features/auth/auth_screen.dart';
import 'package:wordup_daily/features/learning/study_session_plan.dart';

import 'fixtures.dart';

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(Future.value(
          ByteData.sublistView(File(f).readAsBytesSync())));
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
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      '/home/user/flutter';
  await family('MaterialIcons', [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
  ]);
}

Future<void> shot(
  WidgetTester tester,
  String name,
  Widget child, {
  bool dark = false,
  Size size = const Size(1170, 2532),
  List<Override> overrides = const [],
  Duration settle = const Duration(milliseconds: 600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  debugDisableShadows = false;
  addTearDown(() => debugDisableShadows = true);
  await tester.pumpWidget(ProviderScope(
    overrides: [...baseOverrides(), ...overrides],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: child,
    ),
  ));
  await tester.pump(settle);
  await tester.pump(settle);
  await expectLater(
      find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
  // Sürekli animasyonları ve zamanlayıcıları kapat.
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('home light', (tester) async {
    await shot(tester, 'home_light',
        const MainShell(location: '/home', child: HomeScreen()));
  });
  testWidgets('home dark', (tester) async {
    await shot(tester, 'home_dark',
        const MainShell(location: '/home', child: HomeScreen()),
        dark: true);
  });
  testWidgets('home small', (tester) async {
    await shot(tester, 'home_small',
        const MainShell(location: '/home', child: HomeScreen()),
        size: const Size(1080, 2000));
  });
  testWidgets('skeleton', (tester) async {
    await shot(
        tester,
        'skeleton_light',
        const MainShell(
            location: '/words',
            child: Scaffold(
                body: SafeArea(child: SkeletonPage()))),
        settle: const Duration(milliseconds: 500));
  });
  testWidgets('path light', (tester) async {
    await shot(tester, 'path_light',
        const MainShell(location: '/dialogues', child: LearningPathScreen()));
  });
  testWidgets('path dark', (tester) async {
    await shot(tester, 'path_dark',
        const MainShell(location: '/dialogues', child: LearningPathScreen()),
        dark: true);
  });
  testWidgets('welcome', (tester) async {
    await shot(tester, 'welcome_light', const WelcomeScreen());
  });
  testWidgets('auth', (tester) async {
    await shot(tester, 'auth_light', const AuthScreen());
  });
  // ignore: unused_local_variable
  final _ = [
    UserProfile,
    LearningUnitStep,
    DailyStreakSummary,
    StudySessionPlan,
    userProfileProvider
  ];
}
