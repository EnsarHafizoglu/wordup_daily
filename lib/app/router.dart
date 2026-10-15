// lib/app/router.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'providers.dart';
import '../features/auth/auth_screen.dart';
import '../features/home/home_screen.dart';
import '../features/learning/learning_screen.dart';
import '../features/learning/evening_test_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/vocabulary/vocabulary_screen.dart';
import '../features/onboarding/level_selection_screen.dart';
import '../features/onboarding/widget_setup_screen.dart';
import '../features/widgets/widget_audio_screen.dart';
import '../features/widgets/widget_action_screen.dart';
import '../core/theme/app_theme.dart';

// Onboarding'in tamamlanıp tamamlanmadığını tutan basit StateProvider.
// main.dart'ta SharedPreferences'tan okuyup bu provider set edilir.
// Bu sayede router sadece senkron state'e bakar — döngüsel redirect olmaz.
final onboardingCompletedProvider = StateProvider<bool>((ref) => true);
final widgetSetupCompletedProvider = StateProvider<bool>((ref) => false);

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);
  final onboardingCompleted = ref.watch(onboardingCompletedProvider);
  final widgetSetupCompleted = ref.watch(widgetSetupCompletedProvider);

  return GoRouter(
    initialLocation: '/home',
    redirect: (context, state) {
      final isLoading = authState.isLoading;
      if (isLoading) return null;

      final isAuthenticated = authState.whenOrNull(
            data: (s) => s.session != null,
          ) ??
          false;

      final path = state.matchedLocation;
      final isAuthRoute = path == '/auth';
      final isLevelRoute = path.startsWith('/level-selection');
      final isWidgetSetupRoute = path == '/widget-onboarding';

      // 1. Giriş yapılmamışsa → auth
      if (!isAuthenticated && !isAuthRoute) return '/auth';

      // 2. Giriş yapılmış + auth sayfasındaysa
      if (isAuthenticated && isAuthRoute) {
        if (!onboardingCompleted) return '/level-selection';
        if (!widgetSetupCompleted) return '/widget-onboarding';
        return '/home';
      }

      // 3. Giriş yapılmış + onboarding tamamlanmamış + onboarding sayfasında değilse
      if (isAuthenticated && !onboardingCompleted && !isLevelRoute) {
        return '/level-selection';
      }

      if (isAuthenticated &&
          onboardingCompleted &&
          !widgetSetupCompleted &&
          !isWidgetSetupRoute) {
        return '/widget-onboarding';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/auth',
        name: 'auth',
        builder: (context, state) => const AuthScreen(),
      ),
      // İlk açılış seviye seçimi
      GoRoute(
        path: '/level-selection',
        name: 'level-selection',
        builder: (context, state) => const LevelSelectionScreen(),
      ),
      // Profil'den seviye değiştirme
      GoRoute(
        path: '/level-selection/edit',
        name: 'level-selection-edit',
        builder: (context, state) =>
            const LevelSelectionScreen(isEditing: true),
      ),
      GoRoute(
        path: '/widget-onboarding',
        name: 'widget-onboarding',
        builder: (context, state) => WidgetSetupScreen(
          fromSettings: state.uri.queryParameters['from'] == 'settings',
        ),
      ),
      GoRoute(
        path: '/widget-audio',
        name: 'widget-audio',
        builder: (context, state) => WidgetAudioScreen(
          word: state.uri.queryParameters['word'] ?? '',
        ),
      ),
      GoRoute(
        path: '/widget-next',
        name: 'widget-next',
        builder: (context, state) => const WidgetActionScreen(),
      ),
      GoRoute(
        path: '/widget-recall',
        name: 'widget-recall',
        builder: (context, state) =>
            const WidgetActionScreen(toggleRecall: true),
      ),
      GoRoute(
        path: '/widget-surprise',
        name: 'widget-surprise',
        builder: (context, state) =>
            const WidgetActionScreen(surpriseAction: 'reveal'),
      ),
      ShellRoute(
        builder: (context, state, child) => MainShell(
          child: child,
          location: state.matchedLocation,
        ),
        routes: [
          GoRoute(
            path: '/home',
            name: 'home',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/words',
            name: 'words',
            builder: (context, state) => VocabularyScreen(
              initialGroup: state.uri.queryParameters['group'] ?? 'daily',
            ),
          ),
          GoRoute(
            path: '/learn',
            name: 'learn',
            builder: (context, state) => LearningScreen(
              initialWordId: state.uri.queryParameters['wordId'],
            ),
          ),
          GoRoute(
            path: '/evening-test',
            name: 'evening-test',
            builder: (context, state) => const EveningTestScreen(),
          ),
          GoRoute(
            path: '/profile',
            name: 'profile',
            builder: (context, state) => const ProfileScreen(),
          ),
        ],
      ),
    ],
  );
});

// ─────────────────────────────────────────────────────────────────────────────

class MainShell extends ConsumerStatefulWidget {
  final Widget child;
  final String location;
  const MainShell({super.key, required this.child, required this.location});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int get _selectedIndex {
    if (widget.location.startsWith('/words')) return 1;
    if (widget.location.startsWith('/learn')) return 2;
    if (widget.location.startsWith('/profile')) return 3;
    return 0;
  }

  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home_rounded),
      label: 'Ana Sayfa',
    ),
    NavigationDestination(
      icon: Icon(Icons.menu_book_outlined),
      selectedIcon: Icon(Icons.menu_book_rounded),
      label: 'Kelimeler',
    ),
    NavigationDestination(
      icon: Icon(Icons.school_outlined),
      selectedIcon: Icon(Icons.school_rounded),
      label: 'Öğren',
    ),
    NavigationDestination(
      icon: Icon(Icons.person_outline_rounded),
      selectedIcon: Icon(Icons.person_rounded),
      label: 'Profilim',
    ),
  ];

  static const _routes = ['/home', '/words', '/learn', '/profile'];

  void _onDestinationSelected(int index) {
    context.go(_routes[index]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widget.child,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppTheme.border, width: 1)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _onDestinationSelected,
          destinations: _destinations,
        ),
      ),
    );
  }
}
