// lib/features/auth/auth_screen.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/services/daily_word_widget_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/username.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/daily_review_repository.dart';
import '../../data/models/user_profile.dart';
import '../../database/database_helper.dart';

/// Giriş ekranı.
///
/// Varsayılan mod kayıtsız başlangıçtır: kullanıcı yalnızca bir kullanıcı adı
/// seçer, arka planda Supabase anonim oturumu açılır. E-posta/şifre ile giriş
/// sadece daha önce hesap oluşturmuş (veya hesabını korumuş) kullanıcılar
/// içindir.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.startWithLogin = false});

  final bool startWithLogin;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

enum _UsernameStatus { idle, checking, available, taken, unknown }

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLogin = false;
  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;
  String? _successMessage;
  _UsernameStatus _usernameStatus = _UsernameStatus.idle;
  Timer? _availabilityDebounce;
  int _availabilityRequest = 0;

  @override
  void initState() {
    super.initState();
    _isLogin = widget.startWithLogin;
    _usernameController.addListener(_onUsernameChanged);
  }

  @override
  void didUpdateWidget(covariant AuthScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.startWithLogin != widget.startWithLogin) {
      _isLogin = widget.startWithLogin;
      _errorMessage = null;
      _successMessage = null;
    }
  }

  @override
  void dispose() {
    _availabilityDebounce?.cancel();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ── Kullanıcı adı ──────────────────────────────────────────────────────────

  void _onUsernameChanged() {
    _availabilityDebounce?.cancel();
    final value = _usernameController.text;
    if (_errorMessage != null) setState(() => _errorMessage = null);
    if (!Username.isValid(value)) {
      if (_usernameStatus != _UsernameStatus.idle) {
        setState(() => _usernameStatus = _UsernameStatus.idle);
      } else {
        setState(() {});
      }
      return;
    }
    setState(() => _usernameStatus = _UsernameStatus.checking);
    final request = ++_availabilityRequest;
    _availabilityDebounce = Timer(const Duration(milliseconds: 450), () async {
      final available =
          await ref.read(authRepositoryProvider).isUsernameAvailable(value);
      if (!mounted || request != _availabilityRequest) return;
      setState(() {
        _usernameStatus = switch (available) {
          true => _UsernameStatus.available,
          false => _UsernameStatus.taken,
          null => _UsernameStatus.unknown,
        };
      });
    });
  }

  Future<void> _startWithUsername() async {
    if (!_formKey.currentState!.validate()) return;
    if (_usernameStatus == _UsernameStatus.taken) {
      setState(() =>
          _errorMessage = 'Bu kullanıcı adı alınmış. Başka bir tane dene.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authRepo = ref.read(authRepositoryProvider);
      final typed = _usernameController.text.trim();
      final profile = await authRepo.startWithUsername(
        typed,
        // Kullanıcı "Ensar" yazdıysa kullanıcı adı "ensar", görünen ad
        // "Ensar" olur.
        displayName: typed,
      );
      await _prepareNewAccount(profile);
      if (mounted) context.go('/learning-plan');
    } on UsernameException catch (e) {
      setState(() {
        _errorMessage = e.message;
        _usernameStatus = _UsernameStatus.taken;
      });
    } catch (e) {
      setState(() => _errorMessage = _parseError(e.toString()));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Yeni (anonim) hesap için yerel durumu sıfırlar ve kurulum akışını açar.
  Future<void> _prepareNewAccount(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString('active_data_account_id') != profile.id) {
      try {
        await DailyWordWidgetService.resetAccountState();
      } catch (_) {
        // Widget depolaması isteğe bağlı; başlangıcı engellememeli.
      }
      await prefs.setString('active_data_account_id', profile.id);
    }
    await prefs.setInt('daily_goal', profile.dailyGoal);
    await prefs.setString('user_level', profile.level);
    await prefs.setBool('welcome_completed', true);
    await prefs.setBool('learning_plan_done', false);
    await prefs.setBool('onboarding_done', false);
    await prefs.setBool('widget_setup_done', false);
    ref.read(welcomeCompletedProvider.notifier).state = true;
    ref.read(learningPlanCompletedProvider.notifier).state = false;
    ref.read(onboardingCompletedProvider.notifier).state = false;
    ref.read(widgetSetupCompletedProvider.notifier).state = false;
    ref.invalidate(userProfileProvider);
  }

  // ── E-posta ile giriş (mevcut hesaplar) ────────────────────────────────────

  Future<void> _signInWithEmail() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final authRepo = ref.read(authRepositoryProvider);
      final response = await authRepo.signInWithEmail(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      final user = response.user;
      if (user != null) await _restoreSignedInAccount(user.id);

      if (mounted) {
        final setupComplete = ref.read(learningPlanCompletedProvider);
        context.go(setupComplete ? '/home' : '/learning-plan');
      }
    } catch (e) {
      setState(() => _errorMessage = _parseError(e.toString()));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendPasswordReset() async {
    final email = _emailController.text.trim();
    if (!email.contains('@')) {
      setState(() => _errorMessage =
          'Şifre sıfırlama bağlantısı için önce e-posta adresini yaz.');
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });
    try {
      await ref.read(authRepositoryProvider).sendPasswordResetEmail(email);
      setState(() => _successMessage =
          'Şifre sıfırlama bağlantısını $email adresine gönderdik.');
    } catch (e) {
      setState(() => _errorMessage = _parseError(e.toString()));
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
    if (message.contains('anonymous sign-ins are disabled') ||
        message.contains('anonymous_provider_disabled')) {
      return 'Kayıtsız giriş şu an kapalı. Lütfen biraz sonra tekrar dene.';
    } else if (message.contains('invalid login credentials')) {
      return 'E-posta veya şifre hatalı.';
    } else if (message.contains('email not confirmed')) {
      return 'E-posta adresini doğruladıktan sonra giriş yapabilirsin.';
    } else if (message.contains('rate limit') ||
        message.contains('over_request_rate_limit')) {
      return 'Çok fazla deneme yapıldı. Birkaç dakika sonra tekrar dene.';
    } else if (message.contains('network') ||
        message.contains('socketexception') ||
        message.contains('failed host lookup')) {
      return 'İnternet bağlantısı yok. Lütfen kontrol et.';
    }
    return 'İşlem tamamlanamadı. Biraz sonra tekrar dene.';
  }

  void _switchMode(bool login) {
    setState(() {
      _isLogin = login;
      _errorMessage = null;
      _successMessage = null;
      _formKey.currentState?.reset();
    });
  }

  // ── Arayüz ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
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
                final form = Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildFormCard(),
                    const SizedBox(height: 12),
                    _buildModeSwitch(),
                  ],
                );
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
                        ],
                      ),
                      SizedBox(height: wide ? 26 : 18),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Expanded(child: _SignupStoryPanel()),
                            const SizedBox(width: 44),
                            Expanded(child: form),
                          ],
                        )
                      else ...[
                        if (!_isLogin) ...[
                          const _SignupStoryPanel(compact: true),
                          const SizedBox(height: 18),
                        ],
                        form,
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

  Widget _buildFormCard() {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(28),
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
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _isLogin ? 'Tekrar hoş geldin 👋' : 'Sana nasıl seslenelim? ✨',
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: 6),
            Text(
              _isLogin
                  ? 'Hesabını koruduğun e-posta ve şifreyle giriş yap.'
                  : 'Kayıt yok, e-posta yok. Bir kullanıcı adı seç ve hemen başla.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            if (_isLogin) ..._buildLoginFields() else ..._buildUsernameField(),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              _MessageBanner(
                message: _errorMessage!,
                color: AppTheme.error,
                icon: Icons.error_outline_rounded,
              ),
            ],
            if (_successMessage != null) ...[
              const SizedBox(height: 16),
              _MessageBanner(
                message: _successMessage!,
                color: AppTheme.teal,
                icon: Icons.check_circle_outline_rounded,
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: _isLoading
                    ? null
                    : (_isLogin ? _signInWithEmail : _startWithUsername),
                style: ElevatedButton.styleFrom(
                  backgroundColor: scheme.primary,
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
                        _isLogin ? 'Giriş Yap' : 'Başla',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
              ),
            ),
            if (!_isLogin) ...[
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.shield_outlined,
                      size: 16, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'İlerlemen hesabına kaydedilir. İstediğin zaman '
                      'Profilim sayfasından e-posta ekleyip hesabını '
                      'koruyabilir, başka cihazda da devam edebilirsin.',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    )
        .animate()
        .fadeIn(delay: 150.ms, duration: 500.ms)
        .slideY(begin: 0.12, end: 0);
  }

  List<Widget> _buildUsernameField() {
    final scheme = Theme.of(context).colorScheme;
    final normalized = Username.normalize(_usernameController.text);
    final typedDiffers =
        normalized.isNotEmpty && normalized != _usernameController.text.trim();

    Widget? suffix;
    String? helper;
    Color? helperColor;
    switch (_usernameStatus) {
      case _UsernameStatus.checking:
        suffix = const Padding(
          padding: EdgeInsets.all(14),
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
        break;
      case _UsernameStatus.available:
        suffix = const Icon(Icons.check_circle_rounded, color: AppTheme.teal);
        helper = '@$normalized kullanılabilir';
        helperColor = AppTheme.teal;
        break;
      case _UsernameStatus.taken:
        suffix = const Icon(Icons.cancel_rounded, color: AppTheme.error);
        helper = '@$normalized alınmış';
        helperColor = AppTheme.error;
        break;
      case _UsernameStatus.idle:
      case _UsernameStatus.unknown:
        if (typedDiffers && Username.isValid(normalized)) {
          helper = 'Kullanıcı adın: @$normalized';
        }
        break;
    }

    return [
      TextFormField(
        controller: _usernameController,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        textCapitalization: TextCapitalization.none,
        maxLength: Username.maxLength + 4,
        style: TextStyle(color: scheme.onSurface),
        decoration: InputDecoration(
          labelText: 'Kullanıcı adı',
          hintText: 'ör. ensar',
          counterText: '',
          prefixIcon: Icon(Icons.alternate_email_rounded,
              color: scheme.onSurfaceVariant),
          suffixIcon: suffix,
          helperText: helper,
          helperStyle: helperColor == null
              ? null
              : TextStyle(color: helperColor, fontWeight: FontWeight.w600),
        ),
        textInputAction: TextInputAction.done,
        onFieldSubmitted: (_) => _startWithUsername(),
        validator: (value) => Username.validate(value ?? ''),
      ),
    ];
  }

  List<Widget> _buildLoginFields() {
    final scheme = Theme.of(context).colorScheme;
    return [
      TextFormField(
        controller: _emailController,
        keyboardType: TextInputType.emailAddress,
        autocorrect: false,
        style: TextStyle(color: scheme.onSurface),
        decoration: InputDecoration(
          labelText: 'E-posta',
          prefixIcon:
              Icon(Icons.email_outlined, color: scheme.onSurfaceVariant),
        ),
        textInputAction: TextInputAction.next,
        validator: (v) {
          if (v == null || v.trim().isEmpty) return 'E-posta gerekli';
          if (!v.contains('@')) return 'Geçerli bir e-posta gir';
          return null;
        },
      ),
      const SizedBox(height: 16),
      TextFormField(
        controller: _passwordController,
        obscureText: _obscurePassword,
        style: TextStyle(color: scheme.onSurface),
        decoration: InputDecoration(
          labelText: 'Şifre',
          prefixIcon:
              Icon(Icons.lock_outline_rounded, color: scheme.onSurfaceVariant),
          suffixIcon: IconButton(
            onPressed: () =>
                setState(() => _obscurePassword = !_obscurePassword),
            icon: Icon(
              _obscurePassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        textInputAction: TextInputAction.done,
        onFieldSubmitted: (_) => _signInWithEmail(),
        validator: (v) => (v == null || v.isEmpty) ? 'Şifre gerekli' : null,
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: _isLoading ? null : _sendPasswordReset,
          child: const Text('Şifremi unuttum'),
        ),
      ),
    ];
  }

  Widget _buildModeSwitch() {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            _isLogin ? 'Yeni misin?' : 'Hesabını daha önce korudun mu?',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ),
        TextButton(
          onPressed: _isLoading ? null : () => _switchMode(!_isLogin),
          child: Text(
            _isLogin ? 'Kullanıcı adıyla başla' : 'E-postayla giriş yap',
            style: TextStyle(
              color: scheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ).animate().fadeIn(delay: 400.ms, duration: 400.ms);
  }
}

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({
    required this.message,
    required this.color,
    required this.icon,
  });

  final String message;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: TextStyle(color: color, fontSize: 13)),
          ),
        ],
      ),
    );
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
