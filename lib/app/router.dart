// lib/app/router.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'providers.dart';
import '../features/auth/auth_screen.dart';
import '../features/legal/privacy_policy.dart';
import '../features/onboarding/welcome_screen.dart';
import '../features/home/home_screen.dart';
import '../features/learning/learning_screen.dart';
import '../features/learning/learning_path_screen.dart';
import '../features/learning/evening_test_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/vocabulary/vocabulary_screen.dart';
import '../features/history/study_history_screen.dart';
import '../features/dialogues/dialogue_detail_screen.dart';
import '../data/models/learning_content_type.dart';
import '../features/onboarding/level_selection_screen.dart';
import '../features/onboarding/widget_setup_screen.dart';
import '../features/onboarding/learning_plan_screen.dart';
import '../features/widgets/widget_audio_screen.dart';
import '../features/social/friends_screen.dart';
import '../features/social/nudge_listener.dart';
import '../data/repositories/social_repository.dart';
import '../core/theme/app_theme.dart';

// Onboarding tamamlanma durumları main.dart'ta SharedPreferences'tan yüklenir.
// Değer değişince sabit router yeniden yönlendirme yapar; başa sarılmaz.
final onboardingCompletedProvider = StateProvider<bool>((ref) => true);
final widgetSetupCompletedProvider = StateProvider<bool>((ref) => false);
final learningPlanCompletedProvider = StateProvider<bool>((ref) => true);
final welcomeCompletedProvider = StateProvider<bool>((ref) => false);

/// Sekmeler ve ana ekranlar arası geçiş: "fade through".
///
/// Eski ekran hafifçe kaybolurken yeni ekran %96'dan büyüyerek ve yukarı
/// süzülerek gelir. Ekranın verisi bu ~320 ms içinde yüklenmeye başladığı için
/// beklemeler geçişin içinde kaybolur.
CustomTransitionPage<void> _fadeThroughPage({
  required GoRouterState state,
  required Widget child,
}) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      child: child,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final fadeIn = CurvedAnimation(
          parent: animation,
          curve: const Interval(.15, 1, curve: Curves.easeOutCubic),
          reverseCurve: Curves.easeInCubic,
        );
        final grow = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutQuart,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: fadeIn,
          child: ScaleTransition(
            scale: Tween<double>(begin: .965, end: 1).animate(grow),
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, .015),
                end: Offset.zero,
              ).animate(grow),
              child: RepaintBoundary(child: child),
            ),
          ),
        );
      },
    );

/// Detay ekranları (diyalog, geçmiş, test) için: sağdan kayarak gelir,
/// alttaki ekran hafifçe geri çekilip kararır. iOS tarzı derinlik hissi.
CustomTransitionPage<void> _pushPage({
  required GoRouterState state,
  required Widget child,
}) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 280),
      child: child,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutQuart,
          reverseCurve: Curves.easeInQuart,
        );
        final fade = CurvedAnimation(
          parent: animation,
          curve: const Interval(0, .6, curve: Curves.easeOut),
          reverseCurve: Curves.easeIn,
        );
        return DecoratedBoxTransition(
          decoration: DecorationTween(
            begin: const BoxDecoration(),
            end: BoxDecoration(boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .10),
                blurRadius: 24,
              ),
            ]),
          ).animate(curved),
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(.22, 0),
              end: Offset.zero,
            ).animate(curved),
            child: FadeTransition(
              opacity: fade,
              child: RepaintBoundary(child: child),
            ),
          ),
        );
      },
    );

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
      final welcomeCompleted = ref.read(welcomeCompletedProvider);
      final isLoading = authState.isLoading;
      if (isLoading) return null;

      final isAuthenticated = authState.whenOrNull(
            data: (s) => s.session != null,
          ) ??
          false;

      final path = state.matchedLocation;
      // Davet linki (wordupdaily:///davet?kod=ABC123): kod saklanır ve
      // kullanıcı adı alındıktan sonra otomatik kullanılır.
      if (path == '/davet') {
        final code = state.uri.queryParameters['kod'] ??
            state.uri.queryParameters['code'] ??
            '';
        if (code.isNotEmpty) {
          SocialRepository.savePendingInvite(code).then((_) {
            ref.invalidate(socialProvider);
          });
        }
        if (!isAuthenticated) return welcomeCompleted ? '/start' : '/welcome';
        return '/friends';
      }
      // Google/Apple tarayıcı girişinden dönüş (wordupdaily:///login-callback).
      // Oturumu supabase_flutter kurar; burada yalnızca uygun ekrana dönülür.
      if (path == '/login-callback') {
        final setupDone = learningPlanCompleted &&
            onboardingCompleted &&
            widgetSetupCompleted;
        return isAuthenticated && setupDone ? '/home' : '/start';
      }
      if (path == '/gizlilik') return null;
      final isAuthRoute = path == '/start';
      final isWelcomeRoute = path == '/welcome';
      final isLevelRoute = path.startsWith('/level-selection');
      final isWidgetSetupRoute = path == '/widget-onboarding';
      final isLearningPlanRoute = path == '/learning-plan';
      // /start: anonim oturum açıldıktan sonra kullanıcı adı kaydedilirken
      // ekranda kalınır.
      final isAuthFlowOverride = path == '/start';

      // Eski giriş/kayıt rotaları artık kullanıcı adıyla başlangıca yönlenir.
      if (path == '/register' || path == '/auth' || path == '/login') {
        return isAuthenticated ? '/home' : '/start';
      }

      if (isAuthenticated && isWelcomeRoute) {
        if (!learningPlanCompleted) return '/learning-plan';
        if (!onboardingCompleted) return '/level-selection';
        if (!widgetSetupCompleted) return '/widget-onboarding';
        return '/home';
      }

      if (!isAuthenticated && isWelcomeRoute && welcomeCompleted) {
        return '/start';
      }

      // Uygulama açılışında tanıtımı göster; giriş/kayıt rotaları tanıtımdan
      // sonraki kullanıcı seçimi olduğu için doğrudan erişilebilir kalır.
      if (!isAuthenticated && !isAuthRoute && !isWelcomeRoute) {
        return welcomeCompleted ? '/start' : '/welcome';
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
      // Yalnızca yönlendirme için: üstteki redirect kodu saklayıp yönlendirir.
      GoRoute(
        path: '/davet',
        builder: (context, state) => const SizedBox.shrink(),
      ),
      GoRoute(
        path: '/gizlilik',
        pageBuilder: (context, state) => _pushPage(
            state: state, child: const PrivacyPolicyScreen()),
      ),
      GoRoute(
        path: '/login-callback',
        builder: (context, state) => const SizedBox.shrink(),
      ),
      GoRoute(
        path: '/welcome',
        name: 'welcome',
        pageBuilder: (context, state) =>
            _fadeThroughPage(state: state, child: const WelcomeScreen()),
      ),
      GoRoute(
        path: '/start',
        name: 'start',
        pageBuilder: (context, state) =>
            _fadeThroughPage(state: state, child: const AuthScreen()),
      ),
      GoRoute(
        path: '/auth',
        name: 'auth',
        redirect: (context, state) => '/start',
      ),
      GoRoute(
        path: '/login',
        name: 'login',
        redirect: (context, state) => '/start',
      ),
      GoRoute(
        path: '/register',
        name: 'register',
        redirect: (context, state) => '/start',
      ),
      GoRoute(
        path: '/learning-plan',
        name: 'learning-plan',
        pageBuilder: (context, state) => _fadeThroughPage(
          state: state,
          child: const LearningPlanScreen(),
        ),
      ),
      // İlk açılış seviye seçimi
      GoRoute(
        path: '/level-selection',
        name: 'level-selection',
        pageBuilder: (context, state) => _fadeThroughPage(
          state: state,
          child: const LevelSelectionScreen(),
        ),
      ),
      // Profil'den seviye değiştirme
      GoRoute(
        path: '/level-selection/edit',
        name: 'level-selection-edit',
        pageBuilder: (context, state) => _pushPage(
          state: state,
          child: const LevelSelectionScreen(isEditing: true),
        ),
      ),
      GoRoute(
        path: '/widget-onboarding',
        name: 'widget-onboarding',
        pageBuilder: (context, state) => _fadeThroughPage(
          state: state,
          child: WidgetSetupScreen(
            fromSettings: state.uri.queryParameters['from'] == 'settings',
          ),
        ),
      ),
      GoRoute(
        path: '/widget-audio',
        name: 'widget-audio',
        pageBuilder: (context, state) => _pushPage(
          state: state,
          child: WidgetAudioScreen(
            word: state.uri.queryParameters['word'] ?? '',
          ),
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => MainShell(
          location: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/home',
            name: 'home',
            pageBuilder: (context, state) =>
                _fadeThroughPage(state: state, child: const HomeScreen()),
          ),
          GoRoute(
            path: '/history',
            name: 'study-history',
            pageBuilder: (context, state) => _pushPage(
              state: state,
              child: StudyHistoryScreen(
                initialDate: DateTime.tryParse(
                  state.uri.queryParameters['date'] ?? '',
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/history/day',
            name: 'study-history-day',
            pageBuilder: (context, state) => _pushPage(
              state: state,
              child: StudyHistoryDayScreen(
                date: DateTime.tryParse(
                        state.uri.queryParameters['date'] ?? '') ??
                    DateTime.now(),
              ),
            ),
          ),
          GoRoute(
            path: '/words',
            name: 'words',
            pageBuilder: (context, state) => _fadeThroughPage(
              state: state,
              child: VocabularyScreen(
                initialGroup: state.uri.queryParameters['group'] ?? 'daily',
                initialContentType: LearningContentTypeX.fromFilterId(
                  state.uri.queryParameters['type'],
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/dialogues',
            name: 'dialogue-world',
            pageBuilder: (context, state) => _fadeThroughPage(
              state: state,
              child: const LearningPathScreen(),
            ),
          ),
          GoRoute(
            path: '/dialogues/:id',
            name: 'dialogue-detail',
            pageBuilder: (context, state) => _pushPage(
              state: state,
              child: DialogueDetailScreen(
                dialogueId: state.pathParameters['id'] ?? '',
              ),
            ),
          ),
          GoRoute(
            path: '/learn',
            name: 'learn',
            pageBuilder: (context, state) => _fadeThroughPage(
              state: state,
              child: LearningScreen(
                key: ValueKey(state.uri.toString()),
                initialWordId: state.uri.queryParameters['wordId'],
                initialContentType: LearningContentTypeX.fromFilterId(
                  state.uri.queryParameters['type'],
                ),
                startInReview: state.uri.queryParameters['mode'] == 'review',
                resumeSession: state.uri.queryParameters['resume'] == 'true',
                startDailyPlan: state.uri.queryParameters['mode'] == 'plan',
                learningUnitId: state.uri.queryParameters['unitId'],
              ),
            ),
          ),
          GoRoute(
            path: '/evening-test',
            name: 'evening-test',
            pageBuilder: (context, state) => _pushPage(
              state: state,
              child: const EveningTestScreen(),
            ),
          ),
          GoRoute(
            path: '/friends',
            name: 'friends',
            pageBuilder: (context, state) => _pushPage(
              state: state,
              child: const FriendsScreen(),
            ),
          ),
          GoRoute(
            path: '/profile',
            name: 'profile',
            pageBuilder: (context, state) => _fadeThroughPage(
              state: state,
              child: const ProfileScreen(),
            ),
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
    if (widget.location.startsWith('/words') ||
        widget.location.startsWith('/dialogues')) {
      return 1;
    }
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
      body: NudgeListener(child: widget.child),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(14, 0, 14, 8),
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: context.appOutline.withValues(alpha: .7)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                    alpha: Theme.of(context).brightness == Brightness.dark
                        ? .22
                        : .07),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: NavigationBar(
            height: 68,
            selectedIndex: _selectedIndex,
            onDestinationSelected: _onDestinationSelected,
            destinations: _destinations,
          ),
        ),
      ),
    );
  }
}
