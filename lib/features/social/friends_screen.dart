import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/premium.dart';
import '../../data/repositories/social_repository.dart';

/// Seri arkadaşları, Dürt ve "Davet et, ikiniz de kazanın".
class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen({super.key});

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen> {
  final _usernameController = TextEditingController();
  final _codeController = TextEditingController();
  bool _adding = false;
  bool _redeeming = false;
  final Set<String> _busyPairs = {};

  @override
  void dispose() {
    _usernameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  SocialRepository get _repo => ref.read(socialRepositoryProvider);

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _refresh() async {
    ref.invalidate(socialProvider);
    ref.invalidate(dailyStudyStreakProvider);
    await ref.read(socialProvider.future);
  }

  Future<void> _addBuddy() async {
    final username = _usernameController.text.trim();
    if (username.isEmpty || _adding) return;
    FocusScope.of(context).unfocus();
    setState(() => _adding = true);
    try {
      final active = await _repo.requestBuddy(username);
      _usernameController.clear();
      _toast(active
          ? 'Artık seri arkadaşısınız!'
          : 'İstek gönderildi. Kabul edince ortak seriniz başlar.');
      await _refresh();
    } on SocialException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Bağlantı kurulamadı. Biraz sonra tekrar dene.');
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _redeem() async {
    final code = _codeController.text.trim();
    if (code.isEmpty || _redeeming) return;
    FocusScope.of(context).unfocus();
    setState(() => _redeeming = true);
    try {
      final result = await _repo.redeemInvite(code);
      _codeController.clear();
      _toast(result.rewarded
          ? '${result.inviterName} ile ikiniz de 1 seri koruyucu kazandınız!'
          : '${result.inviterName}\'in davetiyle katıldın. İlk durağını '
              'bitirince ikiniz de 1 seri koruyucu kazanacaksınız.');
      await _refresh();
    } on SocialException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Bağlantı kurulamadı. Biraz sonra tekrar dene.');
    } finally {
      if (mounted) setState(() => _redeeming = false);
    }
  }

  Future<void> _withPair(String pairId, Future<void> Function() action) async {
    if (_busyPairs.contains(pairId)) return;
    setState(() => _busyPairs.add(pairId));
    try {
      await action();
      await _refresh();
    } on SocialException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Bağlantı kurulamadı. Biraz sonra tekrar dene.');
    } finally {
      if (mounted) setState(() => _busyPairs.remove(pairId));
    }
  }

  Future<void> _nudge(StreakBuddy buddy) => _withPair(buddy.pairId, () async {
        final result = await _repo.nudge(buddy.pairId);
        HapticFeedback.mediumImpact();
        _toast(switch (result) {
          'already_done' => '${buddy.name} bugünün durağını zaten bitirdi.',
          'already_nudged' => '${buddy.name} bugün zaten dürtüldü.',
          _ => '${buddy.name} dürtüldü 👋',
        });
      });

  Future<void> _confirmRemove(StreakBuddy buddy) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Seri arkadaşını çıkar'),
        content: Text(
          '${buddy.name} ile ortak seriniz sona erecek. Kendi serin etkilenmez.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Çıkar'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _withPair(buddy.pairId, () => _repo.remove(buddy.pairId));
    }
  }

  Future<void> _shareInvite(SocialSnapshot social) async {
    final username = ref.read(userProfileProvider).valueOrNull?.username;
    final shared = await SocialRepository.share(
      SocialRepository.inviteMessage(social.inviteCode, username),
    );
    if (!shared) _toast('Davet metni panoya kopyalandı.');
  }

  @override
  Widget build(BuildContext context) {
    final socialAsync = ref.watch(socialProvider);
    final social = socialAsync.valueOrNull;
    return Scaffold(
      backgroundColor: context.appBackground,
      appBar: AppBar(title: const Text('Seri arkadaşları')),
      body: social == null
          ? socialAsync.isLoading
              ? const SkeletonPage()
              : _ErrorState(onRetry: _refresh)
          : RefreshIndicator(
              onRefresh: _refresh,
              color: AppTheme.accent,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
                    children: [
                      _InviteHero(
                        social: social,
                        onShare: () => _shareInvite(social),
                        onCopy: () async {
                          await Clipboard.setData(
                              ClipboardData(text: social.inviteCode));
                          _toast('Davet kodu kopyalandı.');
                        },
                      ),
                      const SizedBox(height: 12),
                      _FreezeCard(
                        count: social.streakFreezes,
                        usedNow: social.freezesUsedNow,
                      ),
                      if (social.invitedByName != null) ...[
                        const SizedBox(height: 12),
                        _InfoNote(
                          icon: Icons.card_giftcard_rounded,
                          text: social.inviteRewarded
                              ? '${social.invitedByName}\'in davetiyle '
                                  'katıldın. İkiniz de 1 seri koruyucu '
                                  'kazandınız.'
                              : '${social.invitedByName}\'in davetiyle '
                                  'katıldın. İlk durağını bitirince ikiniz '
                                  'de 1 seri koruyucu kazanacaksınız.',
                        ),
                      ] else if (social.canRedeemInvite) ...[
                        const SizedBox(height: 12),
                        _InputCard(
                          eyebrow: 'DAVET KODUN VAR MI?',
                          hint: 'Örn. K7M2QX',
                          controller: _codeController,
                          buttonLabel: 'Kullan',
                          busy: _redeeming,
                          onSubmit: _redeem,
                          capitalization: TextCapitalization.characters,
                          maxLength: 6,
                        ),
                      ],
                      const SizedBox(height: 26),
                      const GoldEyebrow('SERİ ARKADAŞLARIN'),
                      const SizedBox(height: 6),
                      Text(
                        'İkiniz de günün durağını bitirince ortak seriniz '
                        'artar. Arkadaşın unutursa onu dürt.',
                        style: TextStyle(
                            color: context.appOnSurfaceVariant,
                            fontSize: 13,
                            height: 1.4),
                      ),
                      const SizedBox(height: 12),
                      for (final buddy in social.incoming) ...[
                        _RequestCard(
                          buddy: buddy,
                          busy: _busyPairs.contains(buddy.pairId),
                          onAccept: () => _withPair(
                            buddy.pairId,
                            () => _repo.respond(buddy.pairId, accept: true),
                          ),
                          onDecline: () => _withPair(
                            buddy.pairId,
                            () => _repo.respond(buddy.pairId, accept: false),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      for (final buddy in social.active) ...[
                        _BuddyCard(
                          buddy: buddy,
                          meDoneToday: social.meDoneToday,
                          busy: _busyPairs.contains(buddy.pairId),
                          onNudge: () => _nudge(buddy),
                          onRemove: () => _confirmRemove(buddy),
                        ),
                        const SizedBox(height: 10),
                      ],
                      for (final buddy in social.buddies
                          .where((b) => !b.isActive && !b.incoming)) ...[
                        _PendingCard(
                          buddy: buddy,
                          onCancel: () => _withPair(
                              buddy.pairId, () => _repo.remove(buddy.pairId)),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (social.buddies.isEmpty) ...[
                        const _EmptyBuddies(),
                        const SizedBox(height: 10),
                      ],
                      const SizedBox(height: 4),
                      _InputCard(
                        eyebrow: 'SERİ ARKADAŞI EKLE',
                        hint: 'kullanıcı adı',
                        prefix: '@',
                        controller: _usernameController,
                        buttonLabel: 'Ekle',
                        busy: _adding,
                        onSubmit: _addBuddy,
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _InviteHero extends StatelessWidget {
  const _InviteHero({
    required this.social,
    required this.onShare,
    required this.onCopy,
  });

  final SocialSnapshot social;
  final VoidCallback onShare;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final accent = context.heroAccent;
    return Container(
      decoration: context.heroDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -46,
            top: -56,
            child: IgnorePointer(
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: AppTheme.accent
                          .withValues(alpha: isDark ? .14 : .22)),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const GoldEyebrow('DAVET ET, İKİNİZ DE KAZANIN'),
                const SizedBox(height: 10),
                Text(
                  'Arkadaşın katılıp ilk durağını bitirince ikinize de '
                  '1 seri koruyucu.',
                  style: AppTheme.display(
                      fontSize: 19, height: 1.3, color: context.heroFg),
                ),
                const SizedBox(height: 16),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.black : Colors.white)
                        .withValues(alpha: isDark ? .22 : .6),
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    border: Border.all(
                        color: AppTheme.accent.withValues(alpha: .45)),
                  ),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('DAVET KODUN',
                              style: TextStyle(
                                  color: context.heroFgSoft,
                                  fontSize: 9.5,
                                  letterSpacing: 1.2,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(
                            social.inviteCode,
                            style: AppTheme.display(
                              fontSize: 26,
                              letterSpacing: 5,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Kodu kopyala',
                        onPressed: onCopy,
                        icon: Icon(Icons.copy_rounded, color: accent),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                GoldButton(
                  height: 50,
                  label: 'Davet linkini paylaş',
                  icon: Icons.ios_share_rounded,
                  onPressed: onShare,
                ),
                if (social.invitedCount > 0) ...[
                  const SizedBox(height: 10),
                  Text(
                    '${social.invitedCount} arkadaşını davet ettin · '
                    '${social.invitedRewardedCount} ödül kazanıldı',
                    style: TextStyle(
                        color: context.heroFgSoft,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FreezeCard extends StatelessWidget {
  const _FreezeCard({required this.count, required this.usedNow});

  final int count;
  final int usedNow;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppSurfaceCard(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                border:
                    Border.all(color: AppTheme.accent.withValues(alpha: .45)),
              ),
              child: Icon(Icons.ac_unit_rounded,
                  color: context.heroAccent, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$count seri koruyucu',
                    style: TextStyle(
                        color: context.appOnSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    usedNow > 0
                        ? 'Kaçırdığın $usedNow günü seri koruyucu kurtardı. '
                            'Serin devam ediyor.'
                        : 'Bir günü kaçırırsan serin bozulmaz; koruyucu '
                            'kendiliğinden kullanılır.',
                    style: TextStyle(
                        color: context.appOnSurfaceVariant,
                        fontSize: 12.5,
                        height: 1.35),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BuddyAvatar extends StatelessWidget {
  const _BuddyAvatar(this.buddy);
  final StreakBuddy buddy;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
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
      child: Text(
        buddy.initial,
        style: AppTheme.display(
            fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.onGold),
      ),
    );
  }
}

class _BuddyCard extends StatelessWidget {
  const _BuddyCard({
    required this.buddy,
    required this.meDoneToday,
    required this.busy,
    required this.onNudge,
    required this.onRemove,
  });

  final StreakBuddy buddy;
  final bool meDoneToday;
  final bool busy;
  final VoidCallback onNudge;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final accent = context.heroAccent;
    final bothDone = meDoneToday && buddy.buddyDoneToday;
    return Container(
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: AppTheme.accent.withValues(alpha: .38)),
        boxShadow: context.appCardShadow,
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      child: Column(
        children: [
          Row(
            children: [
              _BuddyAvatar(buddy),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(buddy.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.appOnSurface,
                            fontSize: 15,
                            fontWeight: FontWeight.w800)),
                    if (buddy.username != null)
                      Text('@${buddy.username}',
                          style: TextStyle(
                              color: context.appOnSurfaceMuted, fontSize: 12)),
                  ],
                ),
              ),
              const Icon(Icons.local_fire_department_rounded,
                  color: AppTheme.accent, size: 20),
              const SizedBox(width: 3),
              Text('${buddy.jointStreak} gün',
                  style: AppTheme.display(
                      fontSize: 17, fontWeight: FontWeight.w700, color: accent)),
              PopupMenuButton<String>(
                tooltip: 'Seçenekler',
                icon: Icon(Icons.more_vert_rounded,
                    color: context.appOnSurfaceMuted, size: 20),
                onSelected: (_) => onRemove(),
                itemBuilder: (context) => const [
                  PopupMenuItem(
                      value: 'remove', child: Text('Seri arkadaşını çıkar')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                _DayChip(label: 'Sen', done: meDoneToday),
                const SizedBox(width: 6),
                _DayChip(label: buddy.name, done: buddy.buddyDoneToday),
                const Spacer(),
                if (bothDone)
                  const Text('Bugün tamam ✓',
                      style: const TextStyle(
                          color: AppTheme.teal,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800))
                else if (!buddy.buddyDoneToday)
                  GoldButton(
                    expand: false,
                    height: 38,
                    label: buddy.nudgedToday ? 'Dürtüldü' : 'Dürt',
                    icon: buddy.nudgedToday
                        ? Icons.check_rounded
                        : Icons.back_hand_rounded,
                    loading: busy,
                    onPressed: buddy.nudgedToday ? null : onNudge,
                  )
                else
                  Text('Sıra sende',
                      style: TextStyle(
                          color: accent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({required this.label, required this.done});
  final String label;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final color = done ? AppTheme.accent : context.appOutline;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 110),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: done
              ? AppTheme.accent.withValues(alpha: .14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(done ? Icons.check_circle_rounded : Icons.schedule_rounded,
                size: 13,
                color: done ? context.heroAccent : context.appOnSurfaceMuted),
            const SizedBox(width: 4),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: context.appOnSurfaceVariant,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.buddy,
    required this.busy,
    required this.onAccept,
    required this.onDecline,
  });

  final StreakBuddy buddy;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: context.heroDecoration(radius: AppTheme.radiusLg),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          _BuddyAvatar(buddy),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '${buddy.name} seninle seri arkadaşı olmak istiyor.',
              style: TextStyle(
                  color: context.heroFg,
                  fontSize: 13.5,
                  height: 1.35,
                  fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: busy ? null : onDecline,
            child: const Text('Reddet'),
          ),
          GoldButton(
            expand: false,
            height: 38,
            label: 'Kabul et',
            loading: busy,
            onPressed: onAccept,
          ),
        ],
      ),
    );
  }
}

class _PendingCard extends StatelessWidget {
  const _PendingCard({required this.buddy, required this.onCancel});
  final StreakBuddy buddy;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return AppSurfaceCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(
          children: [
            Icon(Icons.hourglass_top_rounded,
                color: context.heroAccent, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text('${buddy.name} isteğini kabul etmedi henüz.',
                  style: TextStyle(
                      color: context.appOnSurfaceVariant, fontSize: 13)),
            ),
            TextButton(onPressed: onCancel, child: const Text('Geri al')),
          ],
        ),
      ),
    );
  }
}

class _EmptyBuddies extends StatelessWidget {
  const _EmptyBuddies();

  @override
  Widget build(BuildContext context) {
    return AppSurfaceCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Icon(Icons.people_alt_outlined,
                color: context.heroAccent, size: 30),
            const SizedBox(height: 8),
            Text('Henüz seri arkadaşın yok',
                style: AppTheme.display(
                    fontSize: 17, color: context.appOnSurface)),
            const SizedBox(height: 4),
            Text(
              'Bir arkadaşını kullanıcı adıyla ekle ya da davet linkini '
              'gönder. Birlikte her gün daha kolay.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: context.appOnSurfaceVariant,
                  fontSize: 12.5,
                  height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoNote extends StatelessWidget {
  const _InfoNote({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.accent.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.accent.withValues(alpha: .35)),
      ),
      child: Row(
        children: [
          Icon(icon, color: context.heroAccent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    color: context.appOnSurface, fontSize: 12.5, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

class _InputCard extends StatelessWidget {
  const _InputCard({
    required this.eyebrow,
    required this.hint,
    required this.controller,
    required this.buttonLabel,
    required this.busy,
    required this.onSubmit,
    this.prefix,
    this.capitalization = TextCapitalization.none,
    this.maxLength,
  });

  final String eyebrow;
  final String hint;
  final String? prefix;
  final TextEditingController controller;
  final String buttonLabel;
  final bool busy;
  final VoidCallback onSubmit;
  final TextCapitalization capitalization;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    return AppSurfaceCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GoldEyebrow(eyebrow),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    textCapitalization: capitalization,
                    autocorrect: false,
                    enableSuggestions: false,
                    maxLength: maxLength,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => onSubmit(),
                    decoration: InputDecoration(
                      hintText: hint,
                      prefixText: prefix,
                      counterText: '',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                GoldButton(
                  expand: false,
                  height: 48,
                  label: buttonLabel,
                  loading: busy,
                  onPressed: onSubmit,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded,
                color: context.appOnSurfaceMuted, size: 36),
            const SizedBox(height: 10),
            Text(
              'Seri arkadaşların yüklenemedi. İnternet bağlantını kontrol et.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.appOnSurfaceVariant),
            ),
            const SizedBox(height: 14),
            GoldButton(
              expand: false,
              label: 'Tekrar dene',
              onPressed: () => onRetry(),
            ),
          ],
        ),
      ),
    );
  }
}
