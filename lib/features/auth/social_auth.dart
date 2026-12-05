// lib/features/auth/social_auth.dart
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/providers.dart';
import '../../core/services/social_sign_in.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/user_profile.dart';
import '../../data/repositories/auth_repository.dart';
import 'account_setup.dart';

/// Uygulama genelinde bildirim göstermek için (ör. tarayıcıdan dönüşte).
final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Anonim hesap tarayıcıda Google/Apple'a bağlanmak üzere; dönüşte bildirim
/// gösterilir.
bool awaitingBrowserLink = false;

/// Bu cihazda gösterilecek sağlayıcılar: Google her yerde, Apple iPhone'da ve
/// (tarayıcı ile) Android'de.
List<SocialProvider> get availableSocialProviders => [
      SocialProvider.google,
      if (kIsWeb || Platform.isIOS || Platform.isAndroid) SocialProvider.apple,
    ];

/// Google/Apple akışının ekranlara dönen sonucu.
enum SocialFlowResult {
  /// Hiçbir şey değişmedi (vazgeçildi veya hata gösterildi).
  none,

  /// Anonim hesap korundu.
  linked,

  /// Tarayıcı açıldı; sonuç dönüşte gelecek.
  pending,

  /// Kayıtlı hesaba girildi ve ana sayfaya geçildi.
  returning,

  /// Yeni hesap açıldı; kullanıcı adı seçilmeli.
  needsUsername,
}

/// Google/Apple ile devam etmenin ortak akışı: bağlama, giriş, "bu hesap
/// zaten kullanılıyor" sorusu ve hata mesajları.
class SocialAuthFlow {
  SocialAuthFlow(this.context, this.ref);

  final BuildContext context;
  final WidgetRef ref;

  /// Son başarılı girişte sağlayıcının verdiği ad (kullanıcı adı önerisi).
  String? suggestedName;

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  Future<SocialFlowResult> run(SocialProvider provider) async {
    try {
      final wasAnonymous = _repo.isAnonymous;
      final result = await _repo.continueWith(provider);
      suggestedName = result.credential?.fullName;
      switch (result.outcome) {
        case SocialAuthOutcome.cancelled:
          return SocialFlowResult.none;
        case SocialAuthOutcome.browserOpened:
          awaitingBrowserLink = wasAnonymous;
          return SocialFlowResult.pending;
        case SocialAuthOutcome.linked:
          ref.invalidate(userProfileProvider);
          _toast('Hesabın ${provider.label} ile korunuyor. '
              'Telefon değişse de ilerlemen seninle.');
          return SocialFlowResult.linked;
        case SocialAuthOutcome.signedIn:
          return await afterSignIn();
        case SocialAuthOutcome.identityInUse:
          final credential = result.credential!;
          final switchAccount = await _confirmSwitch(provider);
          if (switchAccount != true) return SocialFlowResult.none;
          await _repo.signInWithCredential(credential);
          return await afterSignIn();
      }
    } on AuthException catch (e) {
      _toast(_authMessage(e, provider));
    } catch (e) {
      _toast(_genericMessage(e, provider));
    }
    return SocialFlowResult.none;
  }

  /// Kayıtlı hesaba ikinci bir giriş yolu (Google ya da Apple) bağlar.
  Future<SocialFlowResult> link(SocialProvider provider) async {
    try {
      final result = await _repo.linkProvider(provider);
      switch (result.outcome) {
        case SocialAuthOutcome.cancelled:
          return SocialFlowResult.none;
        case SocialAuthOutcome.browserOpened:
          awaitingBrowserLink = true;
          return SocialFlowResult.pending;
        case SocialAuthOutcome.linked:
          ref.invalidate(userProfileProvider);
          ref.invalidate(currentUserProvider);
          _toast('${provider.label} bağlandı. Artık iki yolla da aynı '
              'hesaba girersin.');
          return SocialFlowResult.linked;
        case SocialAuthOutcome.identityInUse:
          await showIdentityInUseInfo(context, provider);
          return SocialFlowResult.none;
        case SocialAuthOutcome.signedIn:
          return SocialFlowResult.none;
      }
    } on AuthException catch (e) {
      _toast(_authMessage(e, provider));
    } catch (e) {
      _toast(_genericMessage(e, provider));
    }
    return SocialFlowResult.none;
  }

  /// Google/Apple ile oturum açıldıktan sonra: kayıtlı hesapsa kurulum
  /// atlanır ve ilerleme indirilir, değilse kullanıcı adı istenir.
  ///
  /// Giriş yeni, boş bir hesap açtıysa önce sorulur: kişi daha önce diğer
  /// yolla (Google ↔ Apple) girmiş olabilir. Öyleyse boş hesap silinir ve
  /// eski hesaba geçilir; böylece ilerleme iki hesaba bölünmez.
  Future<SocialFlowResult> afterSignIn() async {
    final user = _repo.currentUser;
    if (user == null) return SocialFlowResult.none;
    UserProfile? profile;
    try {
      profile = await _repo.fetchProfile(user.id);
    } catch (_) {}
    if (profile?.username == null) {
      final used = _repo.linkedProviders;
      final other = used.length == 1
          ? availableSocialProviders.where((p) => p != used.first).firstOrNull
          : null;
      if (other != null && !user.isAnonymous && _repo.isFreshAccount) {
        final useOther = await _askFirstTime(used.first, other);
        if (useOther == true) {
          await _repo.discardFreshAccount();
          ref.invalidate(userProfileProvider);
          final result = await run(other);
          if (result == SocialFlowResult.returning) {
            _toast('Tekrar hoş geldin! ${used.first.label} ile de girmek '
                'için Profilim > Hesap bölümünden bağlayabilirsin.');
          }
          return result;
        }
        if (useOther == null) {
          // Vazgeçti: boş hesap açık kalmasın.
          await _repo.discardFreshAccount();
          ref.invalidate(userProfileProvider);
          return SocialFlowResult.none;
        }
      }
      suggestedName ??= _metadataName(user);
      return SocialFlowResult.needsUsername;
    }
    await restoreReturningAccount(ref, profile!);
    if (context.mounted) context.go('/home');
    _toast('Tekrar hoş geldin, ${profile.displayName ?? profile.username}!');
    return SocialFlowResult.returning;
  }

  static String? _metadataName(User user) {
    final meta = user.userMetadata ?? const {};
    final name = (meta['full_name'] ?? meta['name']) as String?;
    return name == null || name.trim().isEmpty ? null : name.trim();
  }

  /// true: daha önce [other] ile girmiştim; false: yeni hesap aç;
  /// null: vazgeç.
  Future<bool?> _askFirstTime(SocialProvider used, SocialProvider other) {
    if (!context.mounted) return Future.value(false);
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Wordrive\'da ilk kez mi giriş yapıyorsun?'),
        content:
            Text('Bu ${used.label} hesabıyla açılmış bir Wordrive hesabı yok. '
                'Daha önce ${other.label} ile giriş yaptıysan o hesaba geç: '
                'serin ve kelimelerin orada. Yeni hesap açarsan ilerlemen '
                'iki ayrı hesaba bölünür.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Yeni hesap aç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('${other.label} ile gir'),
          ),
        ],
      ),
    );
  }

  Future<bool?> _confirmSwitch(SocialProvider provider) => showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Bu hesap zaten kayıtlı'),
          content: Text(
              'Bu ${provider.label} hesabı başka bir Wordrive hesabına bağlı. '
              'O hesaba geçersen kaldığın yerden devam edersin; bu cihazda '
              'şimdi kullandığın hesabın ilerlemesi geride kalır.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('O hesaba geç'),
            ),
          ],
        ),
      );

  void _toast(String message) {
    final messenger = rootMessengerKey.currentState ??
        (context.mounted ? ScaffoldMessenger.maybeOf(context) : null);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  static String _authMessage(AuthException e, SocialProvider provider) {
    final message = '${e.code ?? ''} ${e.message}'.toLowerCase();
    if (message.contains('provider is not enabled') ||
        message.contains('provider_disabled') ||
        message.contains('unsupported provider')) {
      return '${provider.label} ile giriş henüz açılmadı.';
    }
    if (message.contains('manual linking')) {
      return 'Hesap bağlama şu an kapalı. Biraz sonra tekrar dene.';
    }
    return _genericMessage(e, provider);
  }

  static String _genericMessage(Object e, SocialProvider provider) {
    final message = e.toString().toLowerCase();
    if (message.contains('network') ||
        message.contains('socketexception') ||
        message.contains('failed host lookup')) {
      return 'İnternet bağlantısı yok. Lütfen kontrol et.';
    }
    return '${provider.label} ile devam edilemedi. Biraz sonra tekrar dene.';
  }
}

/// Bağlanmak istenen Google/Apple hesabı başka bir Wordrive hesabına ait.
Future<void> showIdentityInUseInfo(
    BuildContext context, SocialProvider provider) async {
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('Bu ${provider.label} hesabı başka bir hesapta'),
      content: Text(
          'Bu ${provider.label} hesabıyla daha önce ayrı bir Wordrive hesabı '
          'açılmış, ilerlemeler iki hesapta ayrı duruyor. Birini '
          'kullanmayacaksan: o hesaba ${provider.label} ile gir, Profilim > '
          '"Hesabımı sil" ile kapat, sonra buraya dönüp ${provider.label}\'ı '
          'bu hesaba bağla.'),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Anladım'),
        ),
      ],
    ),
  );
}

/// Google / Apple düğmeleri.
class SocialAuthButtons extends StatelessWidget {
  const SocialAuthButtons({
    super.key,
    required this.onPressed,
    this.busy,
  });

  final void Function(SocialProvider provider) onPressed;

  /// Şu an çalışan sağlayıcı (düğmede yükleniyor göstergesi).
  final SocialProvider? busy;

  @override
  Widget build(BuildContext context) {
    final providers = availableSocialProviders;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final provider in providers) ...[
          _SocialButton(
            provider: provider,
            busy: busy == provider,
            onPressed: busy == null ? () => onPressed(provider) : null,
          ),
          if (provider != providers.last) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.provider,
    required this.busy,
    required this.onPressed,
  });

  final SocialProvider provider;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    // Apple'ın kılavuzuna uygun: koyu zeminde beyaz, açık zeminde siyah.
    final apple = provider == SocialProvider.apple;
    final background = apple
        ? (isDark ? Colors.white : Colors.black)
        : (isDark ? const Color(0xFF2A2621) : Colors.white);
    final foreground =
        apple ? (isDark ? Colors.black : Colors.white) : context.appOnSurface;
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledForegroundColor: foreground.withValues(alpha: .5),
          side: BorderSide(
              color: apple ? background : context.appOutline, width: 1.2),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
        ),
        child: busy
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2.2, color: foreground),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  apple
                      ? Icon(Icons.apple, size: 22, color: foreground)
                      : const _GoogleMark(size: 19),
                  const SizedBox(width: 10),
                  Text('${provider.label} ile devam et',
                      style: AppTheme.font(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: foreground)),
                ],
              ),
      ),
    );
  }
}

/// Google'ın dört renkli "G" işareti (resim dosyası gerektirmez).
class _GoogleMark extends StatelessWidget {
  const _GoogleMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GoogleMarkPainter());
}

class _GoogleMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * .2;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    Paint p(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    const deg = 3.1415926535 / 180;
    canvas.drawArc(
        arc, -40 * deg, -100 * deg, false, p(const Color(0xFFEA4335)));
    canvas.drawArc(
        arc, -140 * deg, -90 * deg, false, p(const Color(0xFFFBBC05)));
    canvas.drawArc(
        arc, 130 * deg, -90 * deg, false, p(const Color(0xFF34A853)));
    canvas.drawArc(arc, 40 * deg, -80 * deg, false, p(const Color(0xFF4285F4)));
    canvas.drawRect(
      Rect.fromLTWH(size.width / 2, size.height / 2 - stroke / 2,
          size.width / 2 - stroke * .1, stroke),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
