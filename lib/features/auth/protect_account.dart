// lib/features/auth/protect_account.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/services/social_sign_in.dart';
import '../../core/theme/app_theme.dart';
import 'social_auth.dart';

/// Anonim kullanıcıya, bir durağı bitirdiğinde "İlerlemeni koru" kartını
/// gösterir. Hesap zaten Google/Apple'a bağlıysa hiçbir şey yapmaz.
Future<void> maybeShowProtectAccountSheet(
    BuildContext context, WidgetRef ref) async {
  if (!ref.read(authRepositoryProvider).isAnonymous) return;
  int streak = 0;
  int words = 0;
  try {
    streak = (await ref.read(dailyStudyStreakProvider.future)).count;
  } catch (_) {}
  try {
    final stats = await ref.read(userStatsProvider.future);
    words = (stats['total'] ?? 0) - (stats['new'] ?? 0);
  } catch (_) {}
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => ProtectAccountSheet(streak: streak, words: words),
  );
}

/// "3 günlük serin ve 18 kelimen var" gibi kısa özet.
String progressSummary({required int streak, required int words}) {
  final parts = [
    if (streak > 0) '$streak günlük serin',
    if (words > 0) '$words kelimen',
  ];
  if (parts.isEmpty) return 'İlk durağını bitirdin.';
  return '${parts.join(' ve ')} var.';
}

class ProtectAccountSheet extends ConsumerStatefulWidget {
  const ProtectAccountSheet({
    super.key,
    required this.streak,
    required this.words,
  });

  final int streak;
  final int words;

  @override
  ConsumerState<ProtectAccountSheet> createState() =>
      _ProtectAccountSheetState();
}

class _ProtectAccountSheetState extends ConsumerState<ProtectAccountSheet> {
  SocialProvider? _busy;

  Future<void> _continue(SocialProvider provider) async {
    setState(() => _busy = provider);
    final flow = SocialAuthFlow(context, ref);
    final result = await flow.run(provider);
    if (!mounted) return;
    setState(() => _busy = null);
    switch (result) {
      case SocialFlowResult.none:
        return;
      case SocialFlowResult.needsUsername:
        Navigator.of(context).pop();
        context.go('/start');
      case SocialFlowResult.returning:
        // afterSignIn ana sayfaya geçti; sayfa kapanmış olabilir.
        if (Navigator.of(context).canPop()) Navigator.of(context).pop();
      case SocialFlowResult.linked:
      case SocialFlowResult.pending:
        Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: AppTheme.goldGradient,
                  ),
                  boxShadow: AppTheme.goldShadow,
                ),
                child: const Icon(Icons.shield_rounded,
                    color: AppTheme.onGold, size: 30),
              ),
            ),
            const SizedBox(height: 14),
            Text('İlerlemeni koru',
                textAlign: TextAlign.center, style: text.headlineSmall),
            const SizedBox(height: 6),
            Text(
              '${progressSummary(streak: widget.streak, words: widget.words)} '
              'Telefon değişirse ya da uygulamayı silersen kaybolmasın. '
              'Tek dokunuşla hesabına bağla, kaldığın yerden devam et.',
              textAlign: TextAlign.center,
              style: text.bodyMedium,
            ),
            const SizedBox(height: 18),
            SocialAuthButtons(onPressed: _continue, busy: _busy),
            const SizedBox(height: 6),
            TextButton(
              onPressed:
                  _busy == null ? () => Navigator.of(context).pop() : null,
              child: Text('Şimdi değil',
                  style: TextStyle(color: context.appOnSurfaceVariant)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Profildeki hesap durumu: anonimse koruma düğmeleri, değilse bağlı hesap.
class AccountProtectionCard extends ConsumerStatefulWidget {
  const AccountProtectionCard({super.key});

  @override
  ConsumerState<AccountProtectionCard> createState() =>
      _AccountProtectionCardState();
}

class _AccountProtectionCardState extends ConsumerState<AccountProtectionCard> {
  SocialProvider? _busy;

  Future<void> _continue(SocialProvider provider) async {
    setState(() => _busy = provider);
    final result = await SocialAuthFlow(context, ref).run(provider);
    if (!mounted) return;
    setState(() => _busy = null);
    if (result == SocialFlowResult.needsUsername) context.go('/start');
  }

  Future<void> _link(SocialProvider provider) async {
    setState(() => _busy = provider);
    await SocialAuthFlow(context, ref).link(provider);
    if (!mounted) return;
    setState(() => _busy = null);
  }

  @override
  Widget build(BuildContext context) {
    // Oturum değişince (bağlama sonrası) kart yenilensin.
    ref.watch(currentUserProvider);
    final repo = ref.watch(authRepositoryProvider);
    final linked = repo.linkedProviders;
    if (!repo.isAnonymous && linked.isNotEmpty) {
      final email = repo.linkedEmail;
      final missing =
          availableSocialProviders.where((p) => !linked.contains(p)).toList();
      return AppSurfaceCard(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppTheme.accent.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  ),
                  child: const Icon(Icons.verified_user_rounded,
                      color: AppTheme.accentDark),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          'Hesabın ${linked.map((p) => p.label).join(' ve ')} '
                          'ile korunuyor',
                          style: TextStyle(
                              color: context.appOnSurface,
                              fontWeight: FontWeight.w800)),
                      if (email != null)
                        Text(email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: context.appOnSurfaceVariant,
                                fontSize: 12.5)),
                    ],
                  ),
                ),
              ]),
              if (missing.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Bazen ${missing.map((p) => p.label).join(' ya da ')} ile mi '
                  'giriyorsun? Onu da bağla; hangi yolla girersen gir aynı '
                  'hesaba, aynı kelimelere ulaşırsın.',
                  style: TextStyle(
                      color: context.appOnSurfaceVariant,
                      fontSize: 12.5,
                      height: 1.4),
                ),
                const SizedBox(height: 10),
                for (final provider in missing)
                  OutlinedButton.icon(
                    onPressed: _busy == null ? () => _link(provider) : null,
                    icon: _busy == provider
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(provider == SocialProvider.apple
                            ? Icons.apple
                            : Icons.link_rounded),
                    label: Text('${provider.label} hesabını da bağla'),
                  ),
              ],
            ],
          ),
        ),
      );
    }
    return AppSurfaceCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const Icon(Icons.shield_outlined, color: AppTheme.accentDark),
              const SizedBox(width: 10),
              Expanded(
                child: Text('İlerlemeni koru',
                    style: TextStyle(
                        color: context.appOnSurface,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
              ),
            ]),
            const SizedBox(height: 6),
            Text(
              'Hesabın şu an yalnızca bu telefonda. Google ya da Apple ile '
              'bağlarsan telefon değişse de serin ve kelimelerin seninle kalır.',
              style: TextStyle(
                  color: context.appOnSurfaceVariant,
                  fontSize: 13,
                  height: 1.4),
            ),
            const SizedBox(height: 14),
            SocialAuthButtons(onPressed: _continue, busy: _busy),
          ],
        ),
      ),
    );
  }
}
