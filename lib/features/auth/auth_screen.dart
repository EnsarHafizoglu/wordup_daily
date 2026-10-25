// lib/features/auth/auth_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/services/daily_word_widget_service.dart';
import '../../core/theme/app_theme.dart';
import '../../data/repositories/daily_review_repository.dart';
import '../../data/models/user_profile.dart';
import '../../database/database_helper.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.startWithLogin = true});

  final bool startWithLogin;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _nameController = TextEditingController();

  bool _isLogin = true;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String? _errorMessage;
  String? _successMessage;
  int _registrationStep = 0;
  String _learningPurpose = 'Günlük konuşma';
  int _dailyGoal = 10;
  bool _darkThemeSelected = false;

  static const _purposes = [
    (
      'Günlük konuşma',
      'Günlük sohbetlerde daha rahat olmak',
      Icons.forum_rounded
    ),
    (
      'İş ve kariyer',
      'İş hayatında İngilizcemi geliştirmek',
      Icons.work_outline_rounded
    ),
    (
      'Sınav hazırlığı',
      'Sınavlarda daha başarılı olmak',
      Icons.workspace_premium_rounded
    ),
    (
      'Seyahat',
      'Seyahat ederken özgüvenle konuşmak',
      Icons.flight_takeoff_rounded
    ),
    (
      'Kendimi geliştirmek',
      'Her gün yeni bir şey öğrenmek',
      Icons.auto_awesome_rounded
    ),
  ];

  @override
  void initState() {
    super.initState();
    _isLogin = widget.startWithLogin;
    _darkThemeSelected = ref.read(appThemeModeProvider) == ThemeMode.dark;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final authRepo = ref.read(authRepositoryProvider);

      if (_isLogin) {
        final response = await authRepo.signInWithEmail(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
        final user = response.user;
        if (user != null) await _restoreSignedInAccount(user.id);
      } else {
        final response = await authRepo.signUpWithEmail(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          displayName: _nameController.text.trim().isEmpty
              ? null
              : _nameController.text.trim(),
        );
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('learning_purpose', _learningPurpose);
        await prefs.setInt('daily_goal', _dailyGoal);
        await prefs.setString(
            'theme_mode', _darkThemeSelected ? 'dark' : 'light');
        await prefs.setBool('learning_plan_done', false);
        await prefs.setBool('onboarding_done', false);
        await prefs.setBool('widget_setup_done', false);
        await prefs.setBool('welcome_completed', true);
        ref.read(welcomeCompletedProvider.notifier).state = true;
        ref.read(learningPlanCompletedProvider.notifier).state = false;
        ref.read(onboardingCompletedProvider.notifier).state = false;
        ref.read(widgetSetupCompletedProvider.notifier).state = false;

        if (response.session == null) {
          setState(() {
            _isLogin = true;
            _registrationStep = 3;
            _successMessage =
                'Hesabın oluşturuldu. Devam etmek için e-posta adresine gönderilen doğrulama bağlantısını aç, ardından giriş yap.';
          });
          return;
        }
        final user = response.user;
        if (user != null) await _restoreSignedInAccount(user.id);
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('welcome_completed', true);
      ref.read(welcomeCompletedProvider.notifier).state = true;

      if (mounted) {
        final setupComplete = ref.read(learningPlanCompletedProvider);
        context.go(setupComplete ? '/home' : '/learning-plan');
      }
    } catch (e) {
      setState(() {
        _errorMessage = _parseError(e.toString());
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _restoreSignedInAccount(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final previousAccountId = prefs.getString('active_data_account_id');
    if (previousAccountId != userId) {
      try {
        await DailyWordWidgetService.resetAccountState();
      } catch (_) {
        // Widget storage is optional and must not prevent account sign-in.
      }
      await prefs.setString('active_data_account_id', userId);
    }
    await prefs.setBool('welcome_completed', true);
    ref.read(welcomeCompletedProvider.notifier).state = true;

    final authRepo = ref.read(authRepositoryProvider);
    UserProfile? profile;
    try {
      profile = await authRepo.fetchProfile(userId);
    } catch (_) {
      // Keep account sign-in available if profile lookup is temporarily down.
    }
    await prefs.setInt('daily_goal', profile?.dailyGoal ?? 10);
    await prefs.setString('user_level', profile?.level ?? 'A1');

    var remoteProgress = <String, Map<String, dynamic>>{};
    try {
      final words = ref.read(wordRepositoryProvider);
      remoteProgress = await words.fetchProgressMap(userId);
      await ref.read(vocabularyRepositoryProvider).restoreAccountProgress(
            userId: userId,
            wordRepository: words,
            dailyReviewRepository: DailyReviewRepository(DatabaseHelper()),
          );
    } catch (_) {
      // Keep login available if progress cannot be restored while offline.
    }

    try {
      final vocabulary = ref.read(vocabularyRepositoryProvider);
      final words = await vocabulary.getWords();
      final progress = await vocabulary.getLocalProgress();
      await DailyWordWidgetService.refreshCatalog(
        words,
        progress: progress,
        level: profile?.level ?? 'A1',
        dailyGoal: profile?.dailyGoal ?? 10,
      );
    } catch (_) {
      // Widget catalog refresh is best-effort; account data remains available.
    }

    final accountCreatedAt = profile?.createdAt.toLocal();
    final isRecentUnusedAccount = profile == null ||
        (accountCreatedAt != null &&
            DateTime.now().difference(accountCreatedAt) <
                const Duration(days: 1) &&
            remoteProgress.isEmpty);
    final setupComplete = !isRecentUnusedAccount;
    await prefs.setBool('learning_plan_done', setupComplete);
    await prefs.setBool('onboarding_done', setupComplete);
    await prefs.setBool('widget_setup_done', setupComplete);
    ref.read(learningPlanCompletedProvider.notifier).state = setupComplete;
    ref.read(onboardingCompletedProvider.notifier).state = setupComplete;
    ref.read(widgetSetupCompletedProvider.notifier).state = setupComplete;
    ref.invalidate(userProfileProvider);
    ref.invalidate(userStatsProvider);
    ref.invalidate(wordGroupCountsProvider);
    ref.invalidate(todayNewWordCountProvider);
    ref.invalidate(todayStudiedWordCountProvider);
    ref.invalidate(dailyStudyStreakProvider);
  }

  String _parseError(String error) {
    final message = error.toLowerCase();
    if (message.contains('invalid login credentials')) {
      return 'E-posta veya şifre hatalı.';
    } else if (message.contains('email not confirmed')) {
      return 'E-posta adresini doğruladıktan sonra giriş yapabilirsin.';
    } else if (message.contains('already registered') ||
        message.contains('user already exists')) {
      return 'Bu e-posta adresi zaten kayıtlı.';
    } else if (message.contains('password should be at least') ||
        message.contains('weak_password')) {
      return 'Şifre en az 6 karakter olmalı.';
    } else if (message.contains('invalid email')) {
      return 'Geçerli bir e-posta adresi gir.';
    } else if (message.contains('database error saving new user')) {
      return 'Hesap oluşturulamadı. Biraz sonra tekrar dene.';
    } else if (message.contains('network') ||
        message.contains('socketexception') ||
        message.contains('failed host lookup')) {
      return 'İnternet bağlantısı yok. Lütfen kontrol edin.';
    }
    return 'İşlem tamamlanamadı. Bilgilerini kontrol edip tekrar dene.';
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLogin) return _buildRegistrationPage();

    return Scaffold(
      body: Container(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Logo & Başlık
                _buildHeader(),
                const SizedBox(height: 48),

                // Form Kartı
                _buildFormCard(),
                const SizedBox(height: 24),

                // Toggle Login/Register
                _buildToggleButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRegistrationPage() {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1160),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 820;
                return SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 30 : 20,
                    vertical: 22,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(Icons.auto_stories_rounded,
                                color: scheme.onPrimary, size: 23),
                          ),
                          const SizedBox(width: 11),
                          Text(
                            'WordUp Daily',
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () => context.go('/auth'),
                            icon: const Icon(Icons.login_rounded, size: 18),
                            label: const Text('Giriş yap'),
                          ),
                        ],
                      ),
                      SizedBox(height: wide ? 26 : 18),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Expanded(child: _SignupStoryPanel()),
                            const SizedBox(width: 44),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildFormCard(),
                                  const SizedBox(height: 14),
                                  _buildToggleButton(),
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...[
                        const _SignupStoryPanel(compact: true),
                        const SizedBox(height: 18),
                        _buildFormCard(),
                        const SizedBox(height: 12),
                        _buildToggleButton(),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        // Logo
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Theme.of(context).colorScheme.primary,
                context.appPrimaryDark,
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: 0.4),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Icon(
            Icons.auto_stories_rounded,
            color: context.appSurface,
            size: 42,
          ),
        ).animate().fadeIn(duration: 600.ms).slideY(begin: -0.3, end: 0),
        const SizedBox(height: 20),

        Text(
          'WordUp Daily',
          style: Theme.of(context)
              .textTheme
              .displayLarge
              ?.copyWith(color: Theme.of(context).colorScheme.primary),
          textAlign: TextAlign.center,
        ).animate().fadeIn(delay: 200.ms, duration: 600.ms),

        const SizedBox(height: 8),

        Text(
          'İngilizce kelimelerini her gün büyüt',
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ).animate().fadeIn(delay: 400.ms, duration: 600.ms),
      ],
    );
  }

  Widget _buildFormCard() {
    if (!_isLogin && _registrationStep < 3) {
      return _buildPlanStep();
    }

    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_isLogin) ...[
              Row(
                children: [
                  IconButton(
                    onPressed: () => setState(() => _registrationStep = 2),
                    icon: Icon(Icons.arrow_back_rounded),
                    tooltip: 'Hedef adımına dön',
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: 1,
                        minHeight: 7,
                        backgroundColor:
                            Theme.of(context).colorScheme.outlineVariant,
                        valueColor: AlwaysStoppedAnimation<Color>(
                            Theme.of(context).colorScheme.primary),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text('4/4',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Planın: $_learningPurpose · günde $_dailyGoal kelime',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ],
            Text(
              _isLogin ? 'Hoş Geldin 👋' : 'Hesap Oluştur ✨',
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: 6),
            Text(
              _isLogin
                  ? 'Devam etmek için giriş yap'
                  : 'Ücretsiz hesabınla başla',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 28),

            // İsim Alanı (sadece kayıt modunda)
            if (!_isLogin) ...[
              TextFormField(
                controller: _nameController,
                style:
                    TextStyle(color: Theme.of(context).colorScheme.onSurface),
                decoration: InputDecoration(
                  labelText: 'Adın (isteğe bağlı)',
                  prefixIcon: Icon(Icons.person_outline_rounded,
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
            ],

            // E-posta
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
              decoration: InputDecoration(
                labelText: 'E-posta',
                prefixIcon: Icon(Icons.email_outlined,
                    color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              textInputAction: TextInputAction.next,
              validator: (v) {
                if (v == null || v.isEmpty) return 'E-posta gerekli';
                if (!v.contains('@')) return 'Geçerli bir e-posta girin';
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Şifre
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
              decoration: InputDecoration(
                labelText: 'Şifre',
                prefixIcon: Icon(Icons.lock_outline_rounded,
                    color: Theme.of(context).colorScheme.onSurfaceVariant),
                suffixIcon: IconButton(
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              textInputAction:
                  _isLogin ? TextInputAction.done : TextInputAction.next,
              onFieldSubmitted: (_) {
                if (_isLogin) {
                  _submit();
                } else {
                  FocusScope.of(context).nextFocus();
                }
              },
              validator: (v) {
                if (v == null || v.isEmpty) return 'Şifre gerekli';
                if (!_isLogin && v.length < 6) {
                  return 'Şifre en az 6 karakter olmalı';
                }
                return null;
              },
            ),

            if (!_isLogin) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _confirmPasswordController,
                obscureText: _obscureConfirmPassword,
                style:
                    TextStyle(color: Theme.of(context).colorScheme.onSurface),
                decoration: InputDecoration(
                  labelText: 'Şifreyi tekrar gir',
                  prefixIcon: Icon(Icons.lock_reset_rounded,
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() =>
                        _obscureConfirmPassword = !_obscureConfirmPassword),
                    icon: Icon(
                      _obscureConfirmPassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Şifreni tekrar gir';
                  }
                  if (value != _passwordController.text) {
                    return 'Şifreler eşleşmiyor';
                  }
                  return null;
                },
              ),
            ],

            // Hata mesajı
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppTheme.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border:
                      Border.all(color: AppTheme.error.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline_rounded,
                        color: AppTheme.error, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(color: AppTheme.error, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (_successMessage != null) ...[
              const SizedBox(height: 16),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppTheme.teal.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border:
                      Border.all(color: AppTheme.teal.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_outline_rounded,
                        color: AppTheme.teal, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _successMessage!,
                        style:
                            const TextStyle(color: AppTheme.teal, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 28),

            // Submit Butonu
            SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _isLoading
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: context.appSurface,
                        ),
                      )
                    : Text(
                        _isLogin ? 'Giriş Yap' : 'Hesap Oluştur',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
              ),
            ),
          ],
        ),
      ),
    )
        .animate()
        .fadeIn(delay: 300.ms, duration: 700.ms)
        .slideY(begin: 0.2, end: 0);
  }

  Widget _buildPlanStep() {
    final isThemeStep = _registrationStep == 0;
    final isPurposeStep = _registrationStep == 1;
    final selectedGoal = _dailyGoal;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            if (_registrationStep > 0)
              IconButton(
                onPressed: () => setState(() => _registrationStep--),
                icon: Icon(Icons.arrow_back_rounded),
              )
            else
              const SizedBox(width: 48),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (_registrationStep + 1) / 4,
                  minHeight: 7,
                  backgroundColor: scheme.outlineVariant,
                  valueColor: AlwaysStoppedAnimation<Color>(
                      Theme.of(context).colorScheme.primary),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text('${_registrationStep + 1}/4',
                style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 18),
          Text(
            isThemeStep
                ? 'Nasıl görünmesini istersin?'
                : isPurposeStep
                    ? 'İngilizceyi ne için öğreniyorsun?'
                    : 'Sana uygun bir tempo seç',
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800, height: 1.15),
          ),
          const SizedBox(height: 6),
          Text(
            isThemeStep
                ? 'Bu görünüm tercihini daha sonra profilinden değiştirebilirsin.'
                : isPurposeStep
                    ? 'Hedefini seç, sana göre bir öğrenme planı hazırlayalım.'
                    : 'Her gün ayırabileceğin kısa bir süre yeterli.',
            style: TextStyle(color: scheme.onSurfaceVariant, height: 1.4),
          ),
          const SizedBox(height: 18),
          if (isThemeStep) ...[
            _RegistrationChoice(
              icon: Icons.light_mode_rounded,
              title: 'Açık tema',
              subtitle: 'Aydınlık, sıcak ve ferah görünüm',
              selected: !_darkThemeSelected,
              onTap: () => _selectTheme(false),
            ),
            const SizedBox(height: 10),
            _RegistrationChoice(
              icon: Icons.dark_mode_rounded,
              title: 'Koyu tema',
              subtitle: 'Düşük ışıkta rahat çalışma görünümü',
              selected: _darkThemeSelected,
              onTap: () => _selectTheme(true),
            ),
          ] else if (isPurposeStep)
            ..._purposes.map((option) => Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _RegistrationChoice(
                    icon: option.$3,
                    title: option.$1,
                    subtitle: option.$2,
                    selected: _learningPurpose == option.$1,
                    onTap: () => setState(() => _learningPurpose = option.$1),
                  ),
                ))
          else ...[
            _RegistrationChoice(
              icon: Icons.bolt_rounded,
              title: 'Hafif',
              subtitle: 'Günde 5 kelime · yaklaşık 5 dakika',
              selected: selectedGoal == 5,
              onTap: () => setState(() => _dailyGoal = 5),
            ),
            const SizedBox(height: 9),
            _RegistrationChoice(
              icon: Icons.local_fire_department_rounded,
              title: 'Dengeli',
              subtitle: 'Günde 10 kelime · yaklaşık 10 dakika',
              selected: selectedGoal == 10,
              onTap: () => setState(() => _dailyGoal = 10),
            ),
            const SizedBox(height: 9),
            _RegistrationChoice(
              icon: Icons.rocket_launch_rounded,
              title: 'Hızlı',
              subtitle: 'Günde 15 kelime · yaklaşık 15 dakika',
              selected: selectedGoal == 15,
              onTap: () => setState(() => _dailyGoal = 15),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Planın: ${_learningPurpose.toLowerCase()} için günde $_dailyGoal kelime.',
                style: TextStyle(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                    height: 1.4),
              ),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: () => setState(() => _registrationStep++),
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15)),
              ),
              child: Text(
                isThemeStep
                    ? 'Temamı seçtim · Devam et'
                    : isPurposeStep
                        ? 'Hedefimi seçtim · Devam et'
                        : 'Planımı seçtim · Hesap bilgilerine geç',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _selectTheme(bool dark) async {
    setState(() => _darkThemeSelected = dark);
    ref.read(appThemeModeProvider.notifier).state =
        dark ? ThemeMode.dark : ThemeMode.light;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', dark ? 'dark' : 'light');
    await DailyWordWidgetService.updateThemeMode(dark ? 'dark' : 'light');
  }

  Widget _buildToggleButton() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          _isLogin ? 'Hesabın yok mu?' : 'Zaten hesabın var mı?',
          style:
              TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        TextButton(
          onPressed: () {
            setState(() {
              _isLogin = !_isLogin;
              _registrationStep = 0;
              _confirmPasswordController.clear();
              _errorMessage = null;
              _successMessage = null;
              _formKey.currentState?.reset();
            });
          },
          child: Text(
            _isLogin ? 'Kayıt Ol' : 'Giriş Yap',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ).animate().fadeIn(delay: 600.ms, duration: 500.ms);
  }
}

class _SignupStoryPanel extends StatelessWidget {
  const _SignupStoryPanel({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final panel = Container(
      constraints: BoxConstraints(minHeight: compact ? 0 : 560),
      padding: EdgeInsets.all(compact ? 18 : 32),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(compact ? 23 : 32),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary.withValues(alpha: .14),
            scheme.tertiary.withValues(alpha: .09),
            scheme.surfaceContainerLow,
          ],
        ),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: .7)),
      ),
      child: compact
          ? Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SignupEyebrow(color: scheme.primary),
                      const SizedBox(height: 8),
                      Text(
                        'Her gün bir kelime.\nSana göre bir öğrenme planı.',
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 18,
                          height: 1.2,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _SignupWordCard(compact: true),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SignupEyebrow(color: scheme.primary),
                const SizedBox(height: 15),
                Text(
                  'Her gün birkaç dakika.\nBir kelime daha.',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w900,
                        height: 1.12,
                      ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Hedefini seç, kelimeleri gün içinde gör ve doğru zamanda tekrar et.',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    height: 1.5,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 24),
                Center(child: _SignupWordCard()),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Icon(Icons.check_circle_rounded,
                        color: scheme.tertiary, size: 19),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Kısa seanslar · Akıllı tekrar · Kendi tempon',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );

    return panel.animate().fadeIn(duration: 450.ms).slideY(begin: .035, end: 0);
  }
}

class _SignupEyebrow extends StatelessWidget {
  const _SignupEyebrow({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome_rounded, size: 15, color: color),
          const SizedBox(width: 7),
          Text(
            'WORDUP DAILY · SANA ÖZEL',
            style: TextStyle(
              color: color,
              fontSize: 10,
              letterSpacing: 1,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      );
}

class _SignupWordCard extends StatelessWidget {
  const _SignupWordCard({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final card = Container(
      width: compact ? 118 : 250,
      padding: EdgeInsets.all(compact ? 12 : 20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(compact ? 18 : 25),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: .12),
            blurRadius: compact ? 14 : 26,
            offset: Offset(0, compact ? 6 : 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_stories_rounded,
                  color: scheme.primary, size: compact ? 14 : 17),
              const SizedBox(width: 5),
              Text(
                'WORDUP · BUGÜN',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: compact ? 7 : 9,
                  fontWeight: FontWeight.w900,
                  letterSpacing: .5,
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 11 : 20),
          Text(
            'curious',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: compact ? 18 : 28,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            'meraklı',
            style: TextStyle(
              color: scheme.primary,
              fontSize: compact ? 12 : 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (!compact) ...[
            const SizedBox(height: 13),
            Text(
              'I’m curious about the world.',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 17),
            Row(
              children: [
                Icon(Icons.volume_up_rounded, color: scheme.tertiary, size: 18),
                const SizedBox(width: 7),
                Text('Dinle',
                    style: TextStyle(
                        color: scheme.tertiary,
                        fontWeight: FontWeight.w800,
                        fontSize: 11)),
                const Spacer(),
                Icon(Icons.phone_android_rounded,
                    color: scheme.primary, size: 17),
                const SizedBox(width: 4),
                Text('Widget',
                    style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                        fontSize: 10)),
              ],
            ),
          ],
        ],
      ),
    );
    return card
        .animate(onPlay: (controller) => controller.repeat(reverse: true))
        .moveY(begin: 0, end: compact ? -3 : -7, duration: 1800.ms);
  }
}

class _RegistrationChoice extends StatelessWidget {
  const _RegistrationChoice({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Material(
      color: selected ? scheme.primary.withValues(alpha: .12) : scheme.surface,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 21),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(
                            color: scheme.onSurfaceVariant, fontSize: 11.5)),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: color,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
