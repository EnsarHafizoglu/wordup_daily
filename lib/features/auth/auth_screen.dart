// lib/features/auth/auth_screen.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthState, AuthChangeEvent;
import '../../app/providers.dart';
import '../../core/services/social_sign_in.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/username.dart';
import '../../data/repositories/auth_repository.dart';
import 'account_setup.dart';
import 'social_auth.dart';

/// Giriş ekranı.
///
/// Önce Google/Apple ile devam etme ya da hesapsız (anonim) başlama seçilir;
/// ardından kullanıcı adı alınır. Google/Apple ile daha önce kayıtlı olan
/// kullanıcı doğrudan ana sayfaya geçer ve ilerlemesi geri yüklenir.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

enum _UsernameStatus { idle, checking, available, taken, unknown }

enum _AuthStep { choice, username }

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();

  _AuthStep _step = _AuthStep.choice;
  SocialProvider? _socialBusy;
  bool _isLoading = false;
  String? _errorMessage;
  _UsernameStatus _usernameStatus = _UsernameStatus.idle;
  Timer? _availabilityDebounce;
  int _availabilityRequest = 0;
  StreamSubscription<AuthState>? _authSub;
  bool _handlingSignIn = false;

  /// Google/Apple ile oturum açık ama kullanıcı adı henüz seçilmedi.
  bool get _socialAccount {
    final repo = ref.read(authRepositoryProvider);
    return repo.currentUser != null && !repo.isAnonymous;
  }

  @override
  void initState() {
    super.initState();
    _usernameController.addListener(_onUsernameChanged);
    // Tarayıcıyla girişten dönüş veya yarım kalmış Google/Apple kaydı.
    _authSub = ref
        .read(authRepositoryProvider)
        .authStateChanges
        .listen((state) {
      if (state.event == AuthChangeEvent.signedIn &&
          _socialBusy == null &&
          _socialAccount) {
        _handleSocialSignIn();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _socialAccount) _handleSocialSignIn();
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _availabilityDebounce?.cancel();
    _usernameController.dispose();
    super.dispose();
  }

  // ── Google / Apple ─────────────────────────────────────────────────────────

  Future<void> _continueWith(SocialProvider provider) async {
    setState(() {
      _socialBusy = provider;
      _errorMessage = null;
    });
    final flow = SocialAuthFlow(context, ref);
    final result = await flow.run(provider);
    if (!mounted) return;
    setState(() => _socialBusy = null);
    if (result == SocialFlowResult.needsUsername) {
      _showUsernameStep(flow.suggestedName);
    }
  }

  Future<void> _handleSocialSignIn() async {
    if (_handlingSignIn) return;
    _handlingSignIn = true;
    try {
      final flow = SocialAuthFlow(context, ref);
      final result = await flow.afterSignIn();
      if (mounted && result == SocialFlowResult.needsUsername) {
        _showUsernameStep(flow.suggestedName);
      }
    } finally {
      _handlingSignIn = false;
    }
  }

  void _showUsernameStep(String? suggestedName) {
    setState(() => _step = _AuthStep.username);
    if (_usernameController.text.isEmpty && suggestedName != null) {
      final suggestion = Username.normalize(suggestedName.split(' ').first);
      if (Username.isValid(suggestion)) {
        _usernameController.text = suggestion;
      }
    }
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
      // Google/Apple'dan gelen ad görünen ad olarak korunur.
      final metaName = authRepo.isAnonymous
          ? null
          : (authRepo.currentUser?.userMetadata?['full_name'] ??
              authRepo.currentUser?.userMetadata?['name']) as String?;
      final profile = await authRepo.startWithUsername(
        typed,
        // Kullanıcı "Ensar" yazdıysa kullanıcı adı "ensar", görünen ad
        // "Ensar" olur.
        displayName: metaName ?? typed,
      );
      await prepareNewAccount(ref, profile);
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

  String _parseError(String error) {
    final message = error.toLowerCase();
    if (message.contains('anonymous sign-ins are disabled') ||
        message.contains('anonymous_provider_disabled')) {
      return 'Giriş şu an kapalı. Lütfen biraz sonra tekrar dene.';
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
                final form = _buildFormCard();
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
                            'Wordrive',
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
                        const _SignupStoryPanel(compact: true),
                        const SizedBox(height: 18),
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
      child: AnimatedSize(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: _step == _AuthStep.choice
              ? KeyedSubtree(
                  key: const ValueKey('choice'), child: _buildChoice())
              : KeyedSubtree(
                  key: const ValueKey('username'),
                  child: _buildUsernameForm()),
        ),
      ),
    )
        .animate()
        .fadeIn(delay: 150.ms, duration: 500.ms)
        .slideY(begin: 0.12, end: 0);
  }

  /// İlk adım: Google/Apple ile kaydol ya da hesapsız devam et.
  Widget _buildChoice() {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Hadi başlayalım 🚗',
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 6),
        Text(
          'Hesabınla devam et; serin ve kelimelerin telefon değişse de '
          'seninle kalsın. Daha önce kullandıysan kaldığın yerden devam edersin.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 22),
        SocialAuthButtons(onPressed: _continueWith, busy: _socialBusy),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: Divider(color: scheme.outlineVariant)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('veya',
                style: TextStyle(
                    color: scheme.onSurfaceVariant, fontSize: 12.5)),
          ),
          Expanded(child: Divider(color: scheme.outlineVariant)),
        ]),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _socialBusy == null
              ? () => setState(() => _step = _AuthStep.username)
              : null,
          style: TextButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            foregroundColor: scheme.onSurface,
          ),
          child: const Text(
            'Hesapsız devam et',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Hesapsız da her şeyi kullanabilirsin; istediğin zaman profilden '
          'hesabını bağlarsın.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _buildUsernameForm() {
    final scheme = Theme.of(context).colorScheme;
    final social = _socialAccount;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!social)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _isLoading
                    ? null
                    : () => setState(() {
                          _step = _AuthStep.choice;
                          _errorMessage = null;
                        }),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  foregroundColor: scheme.onSurfaceVariant,
                ),
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: const Text('Geri'),
              ),
            ),
          Text(
            social ? 'Son bir adım ✨' : 'Sana nasıl seslenelim? ✨',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const SizedBox(height: 6),
          Text(
            social
                ? 'Bir kullanıcı adı seç; arkadaşların seni bu adla bulacak.'
                : 'Bir kullanıcı adı seç ve hemen başla.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          ..._buildUsernameField(),
          if (_errorMessage != null) ...[
            const SizedBox(height: 16),
            _MessageBanner(
              message: _errorMessage!,
              color: AppTheme.error,
              icon: Icons.error_outline_rounded,
            ),
          ],
          const SizedBox(height: 24),
          SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _startWithUsername,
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
                  : const Text(
                      'Başla',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                  social
                      ? Icons.verified_user_rounded
                      : Icons.shield_outlined,
                  size: 16,
                  color: scheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  social
                      ? 'Hesabın ${ref.read(authRepositoryProvider).linkedProviders.map((p) => p.label).join(' ve ')} '
                          'ile korunuyor. Telefon değişse de ilerlemen seninle.'
                      : 'İlerlemen bu telefonda saklanır. Bir durağı '
                          'bitirdiğinde hesabını Google ya da Apple ile '
                          'bağlayıp koruyabilirsin.',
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
      ),
    );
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
          Flexible(
            child: Text(
              'WORDRIVE · SANA ÖZEL',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 10,
                letterSpacing: 1,
                fontWeight: FontWeight.w900,
              ),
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
              Flexible(
                child: Text(
                  'BUGÜN',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: compact ? 7 : 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .3,
                  ),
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
