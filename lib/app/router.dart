// lib/app/router.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'providers.dart';
import '../features/auth/auth_screen.dart';
import '../features/onboarding/welcome_screen.dart';
import '../features/home/home_screen.dart';
import '../features/learning/learning_screen.dart';
import '../features/learning/evening_test_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/vocabulary/vocabulary_screen.dart';
import '../features/onboarding/level_selection_screen.dart';
import '../features/onboarding/widget_setup_screen.dart';
import '../features/onboarding/learning_plan_screen.dart';
import '../features/widgets/widget_audio_screen.dart';
import '../features/widgets/widget_action_screen.dart';
import '../core/theme/app_theme.dart';

// Onboarding tamamlanma durumları main.dart'ta SharedPreferences'tan yüklenir.
// Değer değişince sabit router yeniden yönlendirme yapar; başa sarılmaz.
final onboardingCompletedProvider = StateProvider<bool>((ref) => true);
final widgetSetupCompletedProvider = StateProvider<bool>((ref) => false);
final learningPlanCompletedProvider = StateProvider<bool>((ref) => true);
final welcomeCompletedProvider = StateProvider<bool>((ref) => false);

final routerProvider = Provider<GoRouter>((ref) {
  final refreshListenable = _RouterRefreshListenable();
  ref.listen(authStateProvider, (_, __) => refreshListenable.refresh());
  ref.listen(
    onboardingCompletedProvider,
    (_, __) => refreshListenable.refresh(),
  );
  ref.listen(
    widgetSetupCompletedProvider,
    (_, __) => refreshListenable.refresh(),
  );
  ref.listen(
    learningPlanCompletedProvider,
    (_, __) => refreshListenable.refresh(),
  );
  ref.listen(
    welcomeCompletedProvider,
    (_, __) => refreshListenable.refresh(),
  );

  final welcomeCompleted = ref.read(welcomeCompletedProvider);
  final router = GoRouter(
    initialLocation: welcomeCompleted ? '/home' : '/welcome',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final authState = ref.read(authStateProvider);
      final onboardingCompleted = ref.read(onboardingCompletedProvider);
      final widgetSetupCompleted = ref.read(widgetSetupCompletedProvider);
      final learningPlanCompleted = ref.read(learningPlanCompletedProvider);
      final isLoading = authState.isLoading;
      if (isLoading) return null;

      final isAuthenticated = authState.whenOrNull(
            data: (s) => s.session != null,
          ) ??
          false;

      final path = state.matchedLocation;
      final isAuthRoute =
          path == '/auth' || path == '/register' || path == '/login';
      final isWelcomeRoute = path == '/welcome';
      final isLevelRoute = path.startsWith('/level-selection');
      final isWidgetSetupRoute = path == '/widget-onboarding';
      final isLearningPlanRoute = path == '/learning-plan';
      final isAuthFlowOverride = path == '/login' ||
          (path == '/register' &&
              state.uri.queryParameters['preview'] == 'true');

      if (isAuthenticated && isWelcomeRoute) {
        if (!learningPlanCompleted) return '/learning-plan';
        if (!onboardingCompleted) return '/level-selection';
        if (!widgetSetupCompleted) return '/widget-onboarding';
        return '/home';
      }

      // Uygulama açılışında tanıtımı göster; giriş/kayıt rotaları tanıtımdan
      // sonraki kullanıcı seçimi olduğu için doğrudan erişilebilir kalır.
      if (!isAuthenticated && !isAuthRoute && !isWelcomeRoute) {
        return '/welcome';
      }

      // 2. Giriş yapılmış + auth sayfasındaysa
      if (isAuthenticated && isAuthRoute && !isAuthFlowOverride) {
        if (!learningPlanCompleted) return '/learning-plan';
        if (!onboardingCompleted) return '/level-selection';
        if (!widgetSetupCompleted) return '/widget-onboarding';
        return '/home';
      }

      if (isAuthenticated &&
          !isAuthFlowOverride &&
          !learningPlanCompleted &&
          !isLearningPlanRoute) {
        return '/learning-plan';
      }

      // 3. Giriş yapılmış + onboarding tamamlanmamış + onboarding sayfasında değilse
      if (isAuthenticated &&
          !isAuthFlowOverride &&
          !onboardingCompleted &&
          !isLevelRoute &&
          !isLearningPlanRoute) {
        return '/level-selection';
      }

      if (isAuthenticated &&
          !isAuthFlowOverride &&
          onboardingCompleted &&
          !widgetSetupCompleted &&
          !isWidgetSetupRoute) {
        return '/widget-onboarding';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/welcome',
        name: 'welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/auth',
        name: 'auth',
        builder: (context, state) => const AuthScreen(),
      ),
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) => const AuthScreen(startWithLogin: true),
      ),
      GoRoute(
        path: '/register',
        name: 'register',
        builder: (context, state) => const AuthScreen(startWithLogin: false),
      ),
      GoRoute(
        path: '/learning-plan',
        name: 'learning-plan',
        builder: (context, state) => const LearningPlanScreen(),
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

  ref.onDispose(() {
    router.dispose();
    refreshListenable.dispose();
  });

  return router;
});

class _RouterRefreshListenable extends ChangeNotifier {
  void refresh() => notifyListeners();
}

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
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.appOutline, width: 1)),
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
