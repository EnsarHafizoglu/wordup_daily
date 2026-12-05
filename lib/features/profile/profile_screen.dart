import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'dart:io';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/services/social_sign_in.dart';
import '../auth/protect_account.dart';
import '../../data/repositories/dialogue_repository.dart';
import '../../data/repositories/social_repository.dart';
import '../../core/services/stop_widget_service.dart';
import '../../core/services/memory_game_reminder_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/premium.dart';
import '../../core/utils/display_name.dart';
import '../../core/utils/username.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/daily_review_repository.dart';
import '../../database/database_helper.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _appVersionLabel = 'Sürüm 1.0.0+1';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);
    final user = ref.watch(currentUserProvider);
    final themeMode = ref.watch(appThemeModeProvider);
    final streak = ref.watch(dailyStudyStreakProvider).valueOrNull?.count ?? 0;
    final todayCount =
        ref.watch(todayStudiedWordCountProvider).valueOrNull ?? 0;

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: profileAsync.when(
          loading: () => const SkeletonPage(),
          error: (_, __) => _MessageState(
            message: 'Profil bilgileri yüklenemedi.',
            action: 'Yeniden dene',
            onPressed: () => ref.invalidate(userProfileProvider),
          ),
          data: (profile) {
            if (profile == null) {
              return const _MessageState(message: 'Profil bilgisi bulunamadı.');
            }
            final name = profile.displayName?.trim().isNotEmpty == true
                ? profile.displayName!.trim()
                : 'Kelime öğrencisi';
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(18, 22, 18, 24),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          Text(
                            'Profilim',
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Hesabını ve öğrenme düzenini yönet',
                            style: TextStyle(
                              color: context.appOnSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _ProfileHeader(
                            name: name,
                            email: [
                              if (profile.username != null)
                                '@${profile.username}',
                              if (user?.email?.isNotEmpty == true) user!.email!,
                            ].join(' · '),
                            level: profile.level,
                            streak: streak,
                            todayCount: todayCount,
                            dailyGoal: profile.dailyGoal,
                            onEditName: () => _editName(context, ref, name),
                            onEditLevel: () =>
                                context.push('/level-selection/edit'),
                          ),
                          const SizedBox(height: 14),
                          const _ProfileSectionLabel('ARKADAŞLAR'),
                          const SizedBox(height: 8),
                          _SettingsCard(children: [
                            _SettingsTile(
                              icon: Icons.people_alt_rounded,
                              color: AppTheme.plumTone(context.isDarkMode),
                              title: 'Arkadaşlar ve davetler',
                              subtitle: _inviteSubtitle(
                                  ref.watch(socialProvider).valueOrNull),
                              onTap: () => context.push('/friends'),
                            ),
                          ]),
                          const SizedBox(height: 14),
                          const _ProfileSectionLabel('HESAP'),
                          const SizedBox(height: 8),
                          const AccountProtectionCard(),
                          const SizedBox(height: 10),
                          _SettingsCard(children: [
                            _SettingsTile(
                              icon: Icons.alternate_email_rounded,
                              color: AppTheme.brandAccent(context.isDarkMode),
                              title: 'Kullanıcı adı',
                              subtitle: profile.username == null
                                  ? 'Henüz seçmedin, dokun ve seç'
                                  : '@${profile.username}',
                              onTap: () => _editUsername(
                                  context, ref, profile.username ?? ''),
                            ),
                            const _TileDivider(),
                            _SettingsTile(
                              icon: Icons.privacy_tip_outlined,
                              color: AppTheme.dialogue(context.isDarkMode),
                              title: 'Gizlilik politikası',
                              subtitle: 'Hangi veriler, neden tutuluyor',
                              onTap: () => context.push('/gizlilik'),
                            ),
                          ]),
                          const SizedBox(height: 14),
                          const _ProfileSectionLabel('TERCİHLER'),
                          const SizedBox(height: 8),
                          _SettingsCard(children: [
                            _MemoryGameReminderSetting(
                              onToggle: (enabled, time) async {
                                final prefs =
                                    await SharedPreferences.getInstance();
                                await prefs.setBool(
                                  MemoryGameReminderService.enabledKey,
                                  enabled,
                                );
                                if (!enabled) {
                                  await MemoryGameReminderService.cancel();
                                  return;
                                }
                                final reminderTime = time ??
                                    const TimeOfDay(hour: 20, minute: 0);
                                await prefs.setInt(
                                    MemoryGameReminderService.hourKey,
                                    reminderTime.hour);
                                await prefs.setInt(
                                    MemoryGameReminderService.minuteKey,
                                    reminderTime.minute);
                                await MemoryGameReminderService.initialize(
                                    requestPermission: true);
                                final completed = await DailyReviewRepository(
                                        DatabaseHelper())
                                    .hasPlayedMemoryGameToday();
                                await MemoryGameReminderService.scheduleDaily(
                                  hour: reminderTime.hour,
                                  minute: reminderTime.minute,
                                  completedToday: completed,
                                );
                              },
                              onChanged: (time) async {
                                final prefs =
                                    await SharedPreferences.getInstance();
                                await prefs.setInt(
                                    MemoryGameReminderService.hourKey,
                                    time.hour);
                                await prefs.setInt(
                                    MemoryGameReminderService.minuteKey,
                                    time.minute);
                                final enabled = prefs.getBool(
                                        MemoryGameReminderService.enabledKey) ??
                                    true;
                                if (!enabled) return;
                                await MemoryGameReminderService.initialize(
                                    requestPermission: true);
                                final completed = await DailyReviewRepository(
                                        DatabaseHelper())
                                    .hasPlayedMemoryGameToday();
                                await MemoryGameReminderService.scheduleDaily(
                                  hour: time.hour,
                                  minute: time.minute,
                                  completedToday: completed,
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                          'Hatırlatma saati ${time.format(context)} olarak güncellendi.'),
                                    ),
                                  );
                                }
                              },
                            ),
                            const _TileDivider(),
                            _ThemeSetting(
                              themeMode: themeMode,
                              onChanged: (mode) => _setThemeMode(ref, mode),
                            ),
                            const _TileDivider(),
                            _SettingsTile(
                              icon: Icons.phone_android_rounded,
                              color: AppTheme.heroAccent(context.isDarkMode),
                              title: 'Kurulum rehberi',
                              subtitle: 'Widget’ı ana ekrana ekle',
                              onTap: () => context
                                  .push('/widget-onboarding?from=settings'),
                            ),
                          ]),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: FilledButton.icon(
                              onPressed: () => _signOut(context, ref),
                              icon: const Icon(Icons.logout_rounded, size: 18),
                              label: const Text('Çıkış yap'),
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    AppTheme.error.withValues(alpha: .12),
                                foregroundColor: AppTheme.error,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Center(
                            child: TextButton(
                              onPressed: () => _deleteAccount(context, ref),
                              style: TextButton.styleFrom(
                                  foregroundColor: context.appOnSurfaceMuted),
                              child: const Text('Hesabımı sil'),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Center(
                            child: Text(
                              'Wordrive · $_appVersionLabel',
                              style: TextStyle(
                                color: context.appOnSurfaceMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _setThemeMode(WidgetRef ref, ThemeMode mode) async {
    ref.read(appThemeModeProvider.notifier).state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'theme_mode_v2',
      mode == ThemeMode.dark ? 'dark' : 'light',
    );
    await StopWidgetService.updateThemeMode(
      mode == ThemeMode.dark ? 'dark' : 'light',
    );
  }

  Future<void> _editName(
      BuildContext context, WidgetRef ref, String currentName) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _EditNameDialog(initialName: currentName),
    );
    if (!context.mounted) return;
    if (name == null) return;
    await _saveProfile(context, ref, displayName: name);
  }

  Future<void> _editUsername(
      BuildContext context, WidgetRef ref, String current) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _FieldDialog(
        title: 'Kullanıcı adı',
        label: 'Kullanıcı adı',
        initialValue: current,
        prefixIcon: Icons.alternate_email_rounded,
        description: 'Harf, rakam, "_" ve "." kullanabilirsin (3-20 karakter).',
        validator: Username.validate,
        onSubmit: (value) async {
          try {
            await ref.read(authRepositoryProvider).claimUsername(value);
            return null;
          } on UsernameException catch (e) {
            return e.message;
          } catch (_) {
            return 'Kaydedilemedi. İnternetini kontrol edip tekrar dene.';
          }
        },
      ),
    );
    if (saved != true) return;
    ref.invalidate(userProfileProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kullanıcı adın kaydedildi.')),
      );
    }
  }

  Future<bool> _saveProfile(BuildContext context, WidgetRef ref,
      {String? displayName, int? dailyGoal}) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return false;
    try {
      await ref.read(authRepositoryProvider).updateProfile(
            userId: user.id,
            displayName: displayName,
            dailyGoal: dailyGoal,
          );
      ref.invalidate(userProfileProvider);
      if (dailyGoal != null) {
        final localSettings = await SharedPreferences.getInstance();
        await localSettings.setInt('daily_goal', dailyGoal);
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil ayarların kaydedildi.')),
        );
      }
      return true;
    } catch (error) {
      if (context.mounted) {
        final message = error is SocketException || error is TimeoutException
            ? 'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.'
            : error is PostgrestException
                ? 'Profil güncellenemedi. Biraz sonra tekrar dene.'
                : error is StateError
                    ? 'Profil güncellemesi doğrulanamadı. Ekranı yenileyip tekrar dene.'
                    : 'Profil güncellenemedi. Girdiğini kontrol edip tekrar dene.';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
      return false;
    }
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(authRepositoryProvider);
    final linked = repo.linkedProviders;
    final protectedAccount = !repo.isAnonymous && linked.isNotEmpty;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: context.appSurface,
        title: const Text('Çıkış yapmak istiyor musun?'),
        content: Text(protectedAccount
            ? 'İlerlemen hesabında güvende. Tekrar '
                '${linked.map((p) => p.label).join(' ya da ')} ile girdiğinde '
                'kaldığın yerden devam edersin.'
            : 'Hesabın henüz Google ya da Apple ile korunmuyor. Çıkış '
                'yaparsan bu hesaba ve ilerlemene bir daha ulaşamazsın. '
                'Önce yukarıdan hesabını korumanı öneririz.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text('Vazgeç')),
          FilledButton.tonal(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text('Çıkış yap')),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(authRepositoryProvider).signOut();
    if (context.mounted) context.go('/start');
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: context.appSurface,
        title: const Text('Hesabın silinsin mi?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.error.withValues(alpha: .10),
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      color: AppTheme.error, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                        'Bu hesaba bir daha erişemezsin. Silinen hesap geri '
                        'getirilemez.',
                        style: TextStyle(
                            color: context.appOnSurface,
                            fontWeight: FontWeight.w800,
                            height: 1.35)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
                'Kullanıcı adın, serin, öğrendiğin kelimeler, diyalog '
                'ilerlemen ve arkadaş bağlantıların kalıcı olarak silinir. '
                'Aynı Google ya da Apple hesabıyla tekrar girersen sıfırdan '
                'yeni, boş bir hesap açılır.',
                style: TextStyle(height: 1.4)),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Vazgeç')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppTheme.error),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Kalıcı olarak sil')),
        ],
      ),
    );
    if (confirmed != true) return;
    final repo = ref.read(authRepositoryProvider);
    final userId = repo.currentUser?.id;
    try {
      await repo.deleteAccount();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Hesap silinemedi. İnternet bağlantını kontrol '
                'edip tekrar dene.')));
      }
      return;
    }
    if (userId != null) {
      try {
        await DatabaseHelper().deleteAccountData(userId);
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('active_data_account_id');
    await DialogueRepository.clearDeviceProgress(prefs);
    await prefs.setBool('learning_plan_done', false);
    await prefs.setBool('onboarding_done', false);
    await prefs.setBool('widget_setup_done', false);
    ref.read(learningPlanCompletedProvider.notifier).state = false;
    ref.read(onboardingCompletedProvider.notifier).state = false;
    ref.read(widgetSetupCompletedProvider.notifier).state = false;
    try {
      await StopWidgetService.clear();
    } catch (_) {}
    if (context.mounted) {
      context.go('/start');
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Hesabın ve verilerin silindi.')));
    }
  }
}

class _EditNameDialog extends StatefulWidget {
  const _EditNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  late final TextEditingController _controller;
  String? _validationMessage;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    try {
      Navigator.of(context).pop(DisplayName.normalize(_controller.text));
    } on FormatException catch (error) {
      setState(() => _validationMessage = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: context.appSurface,
        title: const Text('Adını düzenle'),
        content: TextField(
          controller: _controller,
          autofocus: true,
          maxLength: 60,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          style: TextStyle(color: context.appOnSurface),
          cursorColor: Theme.of(context).colorScheme.primary,
          onSubmitted: (_) => _submit(),
          onChanged: (_) {
            if (_validationMessage != null) {
              setState(() => _validationMessage = null);
            }
          },
          decoration: InputDecoration(
            labelText: 'Ad soyad',
            errorText: _validationMessage,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: _submit,
            child: const Text('Kaydet'),
          ),
        ],
      );
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.name,
    required this.email,
    required this.level,
    required this.streak,
    required this.todayCount,
    required this.dailyGoal,
    required this.onEditName,
    required this.onEditLevel,
  });

  final String name;
  final String email;
  final String level;
  final int streak;
  final int todayCount;
  final int dailyGoal;
  final VoidCallback onEditName;
  final VoidCallback onEditLevel;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? 'W' : name.trim()[0].toUpperCase();
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: context.heroDecoration(radius: 26),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: AppTheme.goldGradient,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: AppTheme.goldShadow,
                ),
                child: Text(initial,
                    style: AppTheme.display(
                        color: AppTheme.onGold,
                        fontSize: 26,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.display(
                            color: context.heroFg, fontSize: 21)),
                    const SizedBox(height: 2),
                    Text(email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.heroFgSoft,
                            fontSize: 11)),
                  ],
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Adını düzenle',
                onPressed: onEditName,
                icon: const Icon(Icons.edit_outlined, size: 18),
                style: IconButton.styleFrom(
                  minimumSize: const Size(42, 42),
                  backgroundColor: AppTheme.accent.withValues(alpha: .14),
                  foregroundColor: context.heroAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _ProfileStat(
                    label: 'SEVİYE',
                    value: level,
                    color: context.heroAccent,
                    onDark: false,
                    onTap: onEditLevel),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ProfileStat(
                  label: 'SERİ',
                  value: '$streak gün',
                  icon: Icons.local_fire_department_rounded,
                  color: AppTheme.coralTone(context.isDarkMode),
                  onDark: false,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ProfileStat(
                    label: 'BUGÜN',
                    value: '$todayCount kelime',
                    color: AppTheme.brandAccent(context.isDarkMode),
                    onDark: false),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: .04, end: 0);
  }
}

class _ProfileSectionLabel extends StatelessWidget {
  const _ProfileSectionLabel(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 3),
        child: Text(
          title,
          style: TextStyle(
            color: context.appOnSurfaceVariant,
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.05,
          ),
        ),
      );
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({
    required this.label,
    required this.value,
    this.icon,
    this.onTap,
    this.color,
    this.onDark = false,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color? color;
  final VoidCallback? onTap;
  final bool onDark;

  @override
  Widget build(BuildContext context) => Material(
        color: onDark
            ? Colors.white.withValues(alpha: .12)
            : color != null
                ? AppTheme.toneTint(color!, context.isDarkMode)
                : context.appSurfaceVariant,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        color: onDark
                            ? Colors.white.withValues(alpha: .72)
                            : color ?? context.appOnSurfaceVariant,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .6)),
                const SizedBox(height: 3),
                Row(
                  children: [
                    if (icon != null) ...[
                      Icon(
                        icon,
                        size: 14,
                        color: onDark
                            ? Colors.white
                            : color ?? context.appOnSurface,
                      ),
                      const SizedBox(width: 2),
                    ],
                    Flexible(
                      child: Text(value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: onDark
                                  ? Colors.white
                                  : label == 'SEVİYE'
                                      ? color ??
                                          Theme.of(context).colorScheme.primary
                                      : context.appOnSurface,
                              fontSize: 17,
                              fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}

class _ThemeSetting extends StatelessWidget {
  const _ThemeSetting({required this.themeMode, required this.onChanged});

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = themeMode == ThemeMode.dark;
    final tone = AppTheme.purple(context.isDarkMode);
    final onTone = AppTheme.onPurple(context.isDarkMode);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.toneTint(tone, context.isDarkMode),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              selected ? Icons.dark_mode_rounded : Icons.wb_sunny_rounded,
              color: tone,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text('Tema',
                style: TextStyle(
                    color: context.appOnSurface, fontWeight: FontWeight.w800)),
          ),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: context.appSurfaceVariant,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                _ThemeChoice(
                  label: 'Açık',
                  icon: Icons.wb_sunny_outlined,
                  selected: !selected,
                  onTap: () => onChanged(ThemeMode.light),
                  activeColor: tone,
                  foregroundColor: onTone,
                ),
                _ThemeChoice(
                  label: 'Koyu',
                  icon: Icons.nightlight_round,
                  selected: selected,
                  onTap: () => onChanged(ThemeMode.dark),
                  activeColor: tone,
                  foregroundColor: onTone,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeChoice extends StatelessWidget {
  const _ThemeChoice({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.activeColor,
    this.foregroundColor,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final Color? activeColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 36),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: selected
                ? (activeColor ?? context.appSurface)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected
                    ? (foregroundColor ?? context.appOnSurface)
                    : context.appOnSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Text(label,
                  style: TextStyle(
                      color: selected
                          ? (foregroundColor ?? context.appOnSurface)
                          : context.appOnSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: context.appSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.appOutline),
        ),
        child: Column(children: children),
      ).animate().fadeIn(delay: 120.ms, duration: 350.ms);
}

class _MemoryGameReminderSetting extends StatefulWidget {
  const _MemoryGameReminderSetting({
    required this.onChanged,
    required this.onToggle,
  });

  final Future<void> Function(TimeOfDay) onChanged;
  final Future<void> Function(bool, TimeOfDay?) onToggle;

  @override
  State<_MemoryGameReminderSetting> createState() =>
      _MemoryGameReminderSettingState();
}

class _MemoryGameReminderSettingState
    extends State<_MemoryGameReminderSetting> {
  TimeOfDay? _time;
  bool _enabled = false;

  @override
  void initState() {
    super.initState();
    _loadTime();
  }

  Future<void> _loadTime() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final hour = prefs.getInt(MemoryGameReminderService.hourKey);
    final minute = prefs.getInt(MemoryGameReminderService.minuteKey);
    final hasSavedTime = hour != null && minute != null;
    setState(() {
      if (hasSavedTime) _time = TimeOfDay(hour: hour, minute: minute);
      _enabled =
          prefs.getBool(MemoryGameReminderService.enabledKey) ?? hasSavedTime;
    });
  }

  Future<void> _editTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 20, minute: 0),
      helpText: 'Günlük hatırlatma saatini seç',
    );
    if (selected == null || !mounted) return;
    await widget.onChanged(selected);
    if (mounted) setState(() => _time = selected);
  }

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.toneTint(
                  AppTheme.coralTone(context.isDarkMode), context.isDarkMode),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.schedule_rounded,
                color: AppTheme.coralTone(context.isDarkMode), size: 20),
          ),
          title: Text('Hafıza oyunu hatırlatması',
              style: TextStyle(
                  color: context.appOnSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w800)),
          subtitle: GestureDetector(
            onTap: _editTime,
            child: Text(
              _time == null
                  ? 'Her gün oynama saatini belirle'
                  : 'Her gün saat ${_time!.format(context)}',
              style:
                  TextStyle(color: context.appOnSurfaceVariant, fontSize: 11),
            ),
          ),
          trailing: Switch.adaptive(
            value: _enabled,
            onChanged: (value) async {
              setState(() => _enabled = value);
              try {
                await widget.onToggle(value, _time);
              } catch (_) {
                if (mounted) setState(() => _enabled = !value);
              }
            },
          ),
          onTap: _editTime,
        ),
      );
}

class _TileDivider extends StatelessWidget {
  const _TileDivider();
  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, indent: 72, endIndent: 16, color: context.appOutline);
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.onTap,
  });
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
                color: AppTheme.toneTint(color, context.isDarkMode),
                borderRadius: BorderRadius.circular(13)),
            child: Icon(icon, color: color, size: 22),
          ),
          title: Text(title,
              style: TextStyle(
                  color: context.appOnSurface, fontWeight: FontWeight.w700)),
          subtitle: Text(subtitle,
              style:
                  TextStyle(color: context.appOnSurfaceVariant, fontSize: 12)),
          trailing: onTap == null
              ? null
              : Icon(Icons.chevron_right_rounded,
                  color: context.appOnSurfaceMuted),
          onTap: onTap,
        ),
      );
}

class _MessageState extends StatelessWidget {
  const _MessageState({required this.message, this.action, this.onPressed});
  final String message;
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(message, textAlign: TextAlign.center),
            if (action != null) ...[
              const SizedBox(height: 12),
              FilledButton(onPressed: onPressed, child: Text(action!)),
            ],
          ]),
        ),
      );
}

/// Tek alanlı (isteğe bağlı onay alanlı) form diyaloğu. [onSubmit] hata
/// mesajı döndürürse diyalog açık kalır ve mesaj alanın altında gösterilir.
class _FieldDialog<T> extends StatefulWidget {
  const _FieldDialog({
    required this.title,
    required this.label,
    required this.validator,
    required this.onSubmit,
    this.initialValue = '',
    this.description,
    this.prefixIcon,
    this.keyboardType,
    this.obscure = false,
    this.confirmLabel,
    this.submitLabel = 'Kaydet',
    this.resultOnSuccess,
  });

  final String title;
  final String label;
  final String? Function(String value) validator;
  final Future<String?> Function(String value) onSubmit;
  final String initialValue;
  final String? description;
  final IconData? prefixIcon;
  final TextInputType? keyboardType;
  final bool obscure;
  final String? confirmLabel;
  final String submitLabel;
  final T Function(String value)? resultOnSuccess;

  @override
  State<_FieldDialog<T>> createState() => _FieldDialogState<T>();
}

class _FieldDialogState<T> extends State<_FieldDialog<T>> {
  late final TextEditingController _controller;
  final _confirmController = TextEditingController();
  String? _error;
  String? _confirmError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final value = _controller.text;
    final error = widget.validator(value);
    final confirmError = widget.confirmLabel != null &&
            error == null &&
            _confirmController.text != value
        ? 'Değerler eşleşmiyor'
        : null;
    if (error != null || confirmError != null) {
      setState(() {
        _error = error;
        _confirmError = confirmError;
      });
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
      _confirmError = null;
    });
    final failure = await widget.onSubmit(value);
    if (!mounted) return;
    if (failure != null) {
      setState(() {
        _saving = false;
        _error = failure;
      });
      return;
    }
    Navigator.of(context).pop(
      widget.resultOnSuccess != null ? widget.resultOnSuccess!(value) : true,
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: context.appSurface,
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.description != null) ...[
              Text(
                widget.description!,
                style: TextStyle(
                  color: context.appOnSurfaceVariant,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
            ],
            TextField(
              controller: _controller,
              autofocus: true,
              autocorrect: false,
              enableSuggestions: !widget.obscure,
              obscureText: widget.obscure,
              keyboardType: widget.keyboardType,
              enabled: !_saving,
              textInputAction: widget.confirmLabel != null
                  ? TextInputAction.next
                  : TextInputAction.done,
              style: TextStyle(color: context.appOnSurface),
              onSubmitted: (_) => widget.confirmLabel != null
                  ? FocusScope.of(context).nextFocus()
                  : _submit(),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: InputDecoration(
                labelText: widget.label,
                errorText: _error,
                errorMaxLines: 3,
                prefixIcon:
                    widget.prefixIcon == null ? null : Icon(widget.prefixIcon),
              ),
            ),
            if (widget.confirmLabel != null) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _confirmController,
                obscureText: widget.obscure,
                enabled: !_saving,
                textInputAction: TextInputAction.done,
                style: TextStyle(color: context.appOnSurface),
                onSubmitted: (_) => _submit(),
                onChanged: (_) {
                  if (_confirmError != null) {
                    setState(() => _confirmError = null);
                  }
                },
                decoration: InputDecoration(
                  labelText: widget.confirmLabel,
                  errorText: _confirmError,
                  prefixIcon: widget.prefixIcon == null
                      ? null
                      : Icon(Icons.lock_reset_rounded),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(widget.submitLabel),
          ),
        ],
      );
}

String _inviteSubtitle(SocialSnapshot? social) {
  if (social == null) return 'Her davet için 1 seri koruyucu';
  return 'Kodun ${social.inviteCode} · ${social.streakFreezes} seri koruyucu';
}
