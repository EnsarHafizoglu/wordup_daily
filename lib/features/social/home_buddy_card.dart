import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/repositories/social_repository.dart';

/// Ana ekrandaki tek satırlık seri arkadaşı kartı: gelen dürtme, bekleyen
/// istek, ortak seri ve Dürt düğmesi ya da davet çağrısı.
class HomeBuddyCard extends ConsumerStatefulWidget {
  const HomeBuddyCard({super.key, this.embedded = false});

  /// Başka bir kartın (gün serisi) altına çizgisiz yerleşir; ana sayfa
  /// böylece kaydırmadan tek ekrana sığar.
  final bool embedded;

  @override
  ConsumerState<HomeBuddyCard> createState() => _HomeBuddyCardState();
}

class _HomeBuddyCardState extends ConsumerState<HomeBuddyCard> {
  bool _busy = false;

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _nudge(StreakBuddy buddy) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result =
          await ref.read(socialRepositoryProvider).nudge(buddy.pairId);
      HapticFeedback.mediumImpact();
      _toast(switch (result) {
        'already_done' => '${buddy.name} bugünün durağını zaten bitirdi.',
        'already_nudged' => '${buddy.name} bugün zaten dürtüldü.',
        _ => '${buddy.name} dürtüldü 👋',
      });
      ref.invalidate(socialProvider);
    } on SocialException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Bağlantı kurulamadı. Biraz sonra tekrar dene.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _dismissNudges() async {
    try {
      await ref.read(socialRepositoryProvider).markNudgesSeen();
    } catch (_) {}
    ref.invalidate(socialProvider);
  }

  @override
  Widget build(BuildContext context) {
    final social = ref.watch(socialProvider).valueOrNull;
    final accent = AppTheme.brandAccent(context.isDarkMode);

    // 1) Gelen dürtme en önemlisi.
    if (social != null && social.nudges.isNotEmpty) {
      final nudge = social.nudges.first;
      final others = social.nudges.length - 1;
      return _Shell(
        embedded: widget.embedded,
        highlighted: true,
        leading: const _Badge(icon: Icons.back_hand_rounded),
        eyebrow: 'DÜRTÜLDÜN',
        title: others > 0
            ? '${nudge.name} ve $others kişi seni dürttü'
            : '${nudge.name} seni dürttü',
        subtitle: social.meDoneToday
            ? 'Bugünün durağını bitirdin, ortak seriniz güvende.'
            : 'Bugünün durağını bitir, ortak serinizi koruyun.',
        trailing: IconButton(
          tooltip: 'Tamam',
          onPressed: _dismissNudges,
          icon: Icon(Icons.close_rounded, color: accent, size: 20),
        ),
        onTap: _dismissNudges,
      );
    }

    // 2) Bekleyen istek.
    final incoming = social?.incoming ?? const <StreakBuddy>[];
    if (incoming.isNotEmpty) {
      return _Shell(
        embedded: widget.embedded,
        highlighted: true,
        leading: _Initial(incoming.first),
        eyebrow: 'SERİ ARKADAŞI İSTEĞİ',
        title: '${incoming.first.name} seninle seri tutmak istiyor',
        subtitle: 'Kabul etmek için dokun.',
        trailing: Icon(Icons.chevron_right_rounded, color: accent),
        onTap: () => context.push('/friends'),
      );
    }

    // 3) Ortak seri: en çok dürtülmesi gereken arkadaş önce.
    final active = [...?social?.active]..sort((a, b) {
        int rank(StreakBuddy x) => x.buddyDoneToday ? 1 : 0;
        final byRank = rank(a).compareTo(rank(b));
        return byRank != 0 ? byRank : b.jointStreak.compareTo(a.jointStreak);
      });
    if (social != null && active.isNotEmpty) {
      final buddy = active.first;
      final more = active.length - 1;
      final Widget trailing;
      if (!buddy.buddyDoneToday) {
        trailing = _NudgeChip(
          label: buddy.nudgedToday ? 'Dürtüldü' : 'Dürt',
          busy: _busy,
          onTap: buddy.nudgedToday ? null : () => _nudge(buddy),
        );
      } else {
        trailing = Icon(Icons.chevron_right_rounded, color: accent);
      }
      final String status;
      if (social.meDoneToday && buddy.buddyDoneToday) {
        status = 'İkiniz de bugünü tamamladınız ✓';
      } else if (buddy.buddyDoneToday) {
        status = '${buddy.name} bitirdi, sıra sende.';
      } else if (social.meDoneToday) {
        status = '${buddy.name} henüz bitirmedi.';
      } else {
        status = 'İkiniz de bugünün durağını bekliyor.';
      }
      return _Shell(
        embedded: widget.embedded,
        leading: _Initial(buddy),
        eyebrow: more > 0 ? 'SERİ ARKADAŞIN · +$more' : 'SERİ ARKADAŞIN',
        title: '${buddy.name} ile ${buddy.jointStreak} gün',
        subtitle: status,
        trailing: trailing,
        onTap: () => context.push('/friends'),
      );
    }

    // 4) Henüz arkadaş yok: davet çağrısı.
    return _Shell(
      embedded: widget.embedded,
      leading: const _Badge(icon: Icons.group_add_rounded),
      eyebrow: 'SERİ ARKADAŞI',
      title: 'Seriyi bir arkadaşınla tut',
      subtitle: 'Davet et, ikiniz de 1 seri koruyucu kazanın.',
      trailing: Icon(Icons.chevron_right_rounded, color: accent),
      onTap: () => context.push('/friends'),
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({
    required this.leading,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
    this.highlighted = false,
    this.embedded = false,
  });

  final bool embedded;

  final Widget leading;
  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTheme.radiusLg);
    if (embedded) {
      const bottom =
          BorderRadius.vertical(bottom: Radius.circular(AppTheme.radiusLg));
      return Material(
        color: highlighted
            ? AppTheme.brandAccent(context.isDarkMode).withValues(alpha: .10)
            : Colors.transparent,
        borderRadius: bottom,
        child: InkWell(
          borderRadius: bottom,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 9),
            child: _row(context, compact: true),
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: highlighted
          ? context.heroDecoration(radius: AppTheme.radiusLg)
          : BoxDecoration(
              borderRadius: radius,
              color: context.appSurface,
              border: Border.all(color: context.appOutline),
              boxShadow: context.appCardShadow,
            ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: _row(context),
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, {bool compact = false}) {
    return Row(
      children: [
        leading,
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!compact) ...[
                Text(eyebrow,
                    maxLines: 1,
                    style: TextStyle(
                        color: AppTheme.brandAccent(context.isDarkMode),
                        fontSize: 8.5,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 1),
              ],
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: context.appOnSurface,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800)),
              Text(subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: context.appOnSurfaceVariant, fontSize: 11.5)),
            ],
          ),
        ),
        const SizedBox(width: 6),
        trailing,
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: context.isDarkMode ? AppTheme.plumOnDark : AppTheme.plum,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: Colors.white, size: 19),
      );
}

class _Initial extends StatelessWidget {
  const _Initial(this.buddy);
  final StreakBuddy buddy;

  @override
  Widget build(BuildContext context) => Container(
        width: 36,
        height: 36,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: AppTheme.goldGradient,
          ),
          boxShadow: AppTheme.goldShadow,
        ),
        alignment: Alignment.center,
        child: Text(buddy.initial,
            style: AppTheme.display(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppTheme.onGold)),
      );
}

class _NudgeChip extends StatelessWidget {
  const _NudgeChip({required this.label, required this.busy, this.onTap});
  final String label;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: onTap == null ? .55 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: enabled ? onTap : null,
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                  colors: AppTheme.ctaGradient(context.isDarkMode)),
              boxShadow: onTap == null
                  ? null
                  : AppTheme.ctaShadow(context.isDarkMode),
            ),
            child: busy
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.onCta(context.isDarkMode)),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                          onTap == null
                              ? Icons.check_rounded
                              : Icons.back_hand_rounded,
                          size: 14,
                          color: AppTheme.onCta(context.isDarkMode)),
                      const SizedBox(width: 5),
                      Text(label,
                          style: AppTheme.font(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.onCta(context.isDarkMode))),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
