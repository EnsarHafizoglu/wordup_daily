import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/providers.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/daily_word_widget_service.dart';
import '../../core/services/memory_game_reminder_service.dart';
import '../../core/theme/app_theme.dart';
import '../../data/repositories/daily_review_repository.dart';
import '../../database/database_helper.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);
    final statsAsync = ref.watch(userStatsProvider);
    final user = ref.watch(currentUserProvider);
    final themeMode = ref.watch(appThemeModeProvider);

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: profileAsync.when(
          loading: () => Center(
              child: CircularProgressIndicator(
                  color: Theme.of(context).colorScheme.primary)),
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
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _ProfileHeader(name: name, email: user?.email ?? ''),
                      const SizedBox(height: 20),
                      _LevelCard(level: profile.level),
                      const SizedBox(height: 22),
                      const _ProfileSectionHeading(
                        title: 'Öğrenme özeti',
                        subtitle: 'Kelime çalışmalarındaki ilerlemen',
                      ),
                      const SizedBox(height: 12),
                      statsAsync.when(
                        loading: () => Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: CircularProgressIndicator(
                                color: Theme.of(context).colorScheme.primary),
                          ),
                        ),
                        error: (_, __) => const SizedBox.shrink(),
                        data: (stats) => _StatsRow(stats: stats),
                      ),
                      const SizedBox(height: 26),
                      const _ProfileSectionHeading(
                        title: 'Öğrenme tercihleri',
                        subtitle: 'Çalışma düzenini kendine göre ayarla',
                      ),
                      const SizedBox(height: 12),
                      _SettingsCard(children: [
                        _SettingsTile(
                          icon: Icons.person_outline_rounded,
                          color: Theme.of(context).colorScheme.primary,
                          title: 'Adını düzenle',
                          subtitle: name,
                          onTap: () => _editName(context, ref, name),
                        ),
                        const _TileDivider(),
                        _SettingsTile(
                          icon: Icons.flag_outlined,
                          color: AppTheme.warning,
                          title: 'Günlük kelime hedefi',
                          subtitle: '${profile.dailyGoal} kelime',
                          onTap: () =>
                              _editDailyGoal(context, ref, profile.dailyGoal),
                        ),
                        const _TileDivider(),
                        _SettingsTile(
                          icon: Icons.school_outlined,
                          color: AppTheme.accent,
                          title: 'İngilizce seviyem',
                          subtitle: '${profile.level} seviyesini değiştir',
                          onTap: () => context.push('/level-selection/edit'),
                        ),
                        const _TileDivider(),
                        _SettingsTile(
                          icon: Icons.widgets_rounded,
                          color: AppTheme.accent,
                          title: 'Widget çalışma düzeni',
                          subtitle: 'Mod ve kelime gösterim aralığı',
                          onTap: () => _editWidgetBehavior(
                            context,
                            ref,
                            profile.level,
                            profile.dailyGoal,
                          ),
                        ),
                        const _TileDivider(),
                        _MemoryGameReminderSetting(
                          onChanged: (time) async {
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setInt(
                                MemoryGameReminderService.hourKey, time.hour);
                            await prefs.setInt(
                                MemoryGameReminderService.minuteKey,
                                time.minute);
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
                      ]),
                      const SizedBox(height: 14),
                      const _ProfileSectionHeading(
                        title: 'Görünüm',
                        subtitle: 'Uygulamanın temasını seç',
                      ),
                      const SizedBox(height: 12),
                      _AppearanceCard(
                        themeMode: themeMode,
                        onChanged: (mode) => _setThemeMode(ref, mode),
                      ),
                      const SizedBox(height: 22),
                      const _ProfileSectionHeading(
                        title: 'Uygulama ve hesap',
                        subtitle: 'Widget, sürüm bilgisi ve oturum',
                      ),
                      const SizedBox(height: 12),
                      _SettingsCard(children: [
                        _SettingsTile(
                          icon: Icons.widgets_outlined,
                          color: Theme.of(context).colorScheme.primary,
                          title: 'Kurulum rehberi',
                          subtitle: 'Ana ekran widget’ı kurulum adımlarını görüntüle',
                          onTap: () =>
                              context.push('/widget-onboarding?from=settings'),
                        ),
                        const _TileDivider(),
                        _SettingsTile(
                          icon: Icons.info_outline_rounded,
                          color: context.appOnSurfaceVariant,
                          title: 'Uygulama sürümü',
                          subtitle: AppConstants.appVersion,
                        ),
                        const _TileDivider(),
                        _SettingsTile(
                          icon: Icons.logout_rounded,
                          color: AppTheme.error,
                          title: 'Çıkış yap',
                          subtitle: 'Hesabından güvenli şekilde çıkış yap',
                          onTap: () => _signOut(context, ref),
                        ),
                      ]),
                    ]),
                  ),
                ),
              ],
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
      'theme_mode',
      mode == ThemeMode.dark ? 'dark' : 'light',
    );
  }

  Future<void> _editName(
      BuildContext context, WidgetRef ref, String currentName) async {
    final controller = TextEditingController(text: currentName);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: context.appSurface,
        title: Text('Adını düzenle'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          textCapitalization: TextCapitalization.words,
          style: TextStyle(color: context.appOnSurface),
          cursorColor: Theme.of(context).colorScheme.primary,
          decoration: InputDecoration(labelText: 'Ad soyad'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('Vazgeç')),
          FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, controller.text.trim()),
              child: Text('Kaydet')),
        ],
      ),
    );
    controller.dispose();
    if (!context.mounted) return;
    if (name == null) return;
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ad soyad boş bırakılamaz.')),
      );
      return;
    }
    await _saveProfile(context, ref, displayName: name);
  }

  Future<void> _editDailyGoal(
      BuildContext context, WidgetRef ref, int currentGoal) async {
    var selected =
        const [5, 10, 15, 20].contains(currentGoal) ? currentGoal : 10;
    final goal = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: context.appSurface,
          title: Text('Günlük hedef'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$selected kelime',
                  style: Theme.of(context).textTheme.headlineMedium),
              Wrap(
                spacing: 8,
                children: [5, 10, 15, 20]
                    .map((goalOption) => ChoiceChip(
                          label: Text('$goalOption'),
                          selected: selected == goalOption,
                          onSelected: (_) =>
                              setDialogState(() => selected = goalOption),
                        ))
                    .toList(),
              ),
              Text('Her gün ulaşmak istediğin kelime hedefini seç.'),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text('Vazgeç')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, selected),
                child: Text('Kaydet')),
          ],
        ),
      ),
    );
    if (!context.mounted || goal == null) return;
    await _saveProfile(context, ref, dailyGoal: goal);
  }

  Future<void> _editWidgetBehavior(
    BuildContext context,
    WidgetRef ref,
    String level,
    int dailyGoal,
  ) async {
    var selectedMode = await DailyWordWidgetService.mode;
    var selectedInterval = await DailyWordWidgetService.intervalHours;
    if (!context.mounted) return;
    final settings = await showDialog<(String, int)>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: context.appSurface,
          title: Text('Widget çalışma düzeni'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Çalışma modu'),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: selectedMode,
                items: const [
                  DropdownMenuItem(
                      value: 'daily', child: Text('Günlük kelime')),
                  DropdownMenuItem(
                      value: 'smart', child: Text('Akıllı öğrenme')),
                  DropdownMenuItem(value: 'review', child: Text('Tekrar modu')),
                ],
                onChanged: (value) {
                  if (value != null) setDialogState(() => selectedMode = value);
                },
              ),
              const SizedBox(height: 18),
              Text('Yeni kelime gösterim aralığı'),
              const SizedBox(height: 6),
              DropdownButtonFormField<int>(
                initialValue: selectedInterval,
                items: const [
                  DropdownMenuItem(value: 1, child: Text('Her 1 saat')),
                  DropdownMenuItem(value: 2, child: Text('Her 2 saat')),
                  DropdownMenuItem(value: 4, child: Text('Her 4 saat')),
                  DropdownMenuItem(value: 0, child: Text('Manuel değiştirme')),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(() => selectedInterval = value);
                  }
                },
              ),
              const SizedBox(height: 8),
              Text(
                'Telefonun widget yenileme zamanını işletim sistemi belirler; seçilen aralık kesin saat garantisi vermez.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                (selectedMode, selectedInterval),
              ),
              child: Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted || settings == null) return;
    await DailyWordWidgetService.configure(
      mode: settings.$1,
      intervalHours: settings.$2,
      level: level,
      dailyGoal: dailyGoal,
    );
  }

  Future<void> _saveProfile(BuildContext context, WidgetRef ref,
      {String? displayName, int? dailyGoal}) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;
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
        final dailyReview = DailyReviewRepository(DatabaseHelper());
        await dailyReview.syncWidgetExposures();
        var remoteGoalCompletedDates = <String>{};
        try {
          remoteGoalCompletedDates = await ref
              .read(wordRepositoryProvider)
              .fetchGoalCompletedStudyDateKeys(user.id);
        } catch (_) {}
        await dailyReview.syncWidgetProgress(
          dailyGoal: dailyGoal,
          additionalGoalCompletedDateKeys: remoteGoalCompletedDates,
        );
        await DailyWordWidgetService.configure(
          dailyGoal: dailyGoal,
          level: ref.read(userProfileProvider).valueOrNull?.level,
        );
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil ayarların kaydedildi.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kaydedilemedi: $error')),
        );
      }
    }
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: context.appSurface,
        title: Text('Çıkış yap'),
        content: Text('Hesabından çıkış yapmak istiyor musun?'),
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
    if (context.mounted) context.go('/auth');
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.name, required this.email});
  final String name;
  final String email;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.substring(0, 1).toUpperCase())
        .join();
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.primary.withValues(alpha: .24)),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: .08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -28,
            top: -48,
            child: Container(
              width: 142,
              height: 142,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primary.withValues(alpha: .07),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [scheme.primary, scheme.secondary],
                    ),
                    borderRadius: BorderRadius.circular(21),
                    boxShadow: [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: .24),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Text(
                    initials.isEmpty ? 'W' : initials,
                    style: TextStyle(
                      color: scheme.onPrimary,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PROFİLİM',
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: context.appOnSurface,
                            ),
                      ),
                      if (email.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: context.appOnSurfaceVariant,
                                  ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.auto_awesome_rounded,
                    color: scheme.primary.withValues(alpha: .7), size: 20),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 350.ms).slideY(begin: .08, end: 0);
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.level});
  final String level;

  @override
  Widget build(BuildContext context) {
    final levelColor = switch (level.toUpperCase()) {
      'A1' => AppTheme.levelA1,
      'A2' => AppTheme.levelA2,
      'B1' => AppTheme.levelB1,
      'B2' => AppTheme.levelB2,
      'C1' => AppTheme.levelC1,
      'C2' => AppTheme.levelC2,
      _ => Theme.of(context).colorScheme.primary,
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: levelColor.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: levelColor.withValues(alpha: .28)),
      ),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('İNGİLİZCE SEVİYEN',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: levelColor,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      )),
              Text(level,
                  style: Theme.of(context).textTheme.displayLarge?.copyWith(
                        color: levelColor,
                        fontSize: 42,
                      )),
              Text('Her gün küçük adımlarla ilerle.',
                  style: TextStyle(color: context.appOnSurfaceVariant)),
            ],
          ),
        ),
        Icon(Icons.auto_awesome_rounded, color: levelColor, size: 30),
      ]),
    ).animate().fadeIn(delay: 80.ms, duration: 350.ms);
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.stats});
  final Map<String, int> stats;

  @override
  Widget build(BuildContext context) => Row(children: [
        _StatChip(
            label: 'Toplam',
            value: stats['total'] ?? 0,
            icon: Icons.menu_book_rounded,
            color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        _StatChip(
            label: 'Öğrenildi',
            value: stats['mastered'] ?? 0,
            icon: Icons.check_circle_rounded,
            color: AppTheme.teal),
        const SizedBox(width: 8),
        _StatChip(
            label: 'Çalışılıyor',
            value: (stats['learning'] ?? 0) + (stats['review'] ?? 0),
            icon: Icons.autorenew_rounded,
            color: AppTheme.coral),
      ]);
}

class _StatChip extends StatelessWidget {
  const _StatChip(
      {required this.label,
      required this.value,
      required this.icon,
      required this.color});
  final String label;
  final int value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 13),
          decoration: BoxDecoration(
            color: color.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: .3)),
          ),
          child: Column(children: [
            Icon(icon, color: color, size: 17),
            const SizedBox(height: 5),
            Text('$value',
                style: TextStyle(
                    color: color, fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 2),
            Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: context.appOnSurfaceVariant, fontSize: 11)),
          ]),
        ),
      );
}

class _ProfileSectionHeading extends StatelessWidget {
  const _ProfileSectionHeading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: context.appOnSurface,
                    fontWeight: FontWeight.w900,
                  ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: TextStyle(
                color: context.appOnSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
}

class _AppearanceCard extends StatelessWidget {
  const _AppearanceCard({required this.themeMode, required this.onChanged});

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = themeMode == ThemeMode.dark;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.appOutline),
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
                  color: scheme.primary.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isDark ? 'Koyu tema açık' : 'Açık tema açık',
                      style: TextStyle(
                        color: context.appOnSurface,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Görünüm tercihin bu cihazda saklanır',
                      style: TextStyle(
                        color: context.appOnSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Açık tema'),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Koyu tema'),
                ),
              ],
              selected: {isDark ? ThemeMode.dark : ThemeMode.light},
              onSelectionChanged: (selection) {
                if (selection.isNotEmpty) onChanged(selection.first);
              },
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 140.ms, duration: 350.ms);
  }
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
  const _MemoryGameReminderSetting({required this.onChanged});

  final Future<void> Function(TimeOfDay) onChanged;

  @override
  State<_MemoryGameReminderSetting> createState() =>
      _MemoryGameReminderSettingState();
}

class _MemoryGameReminderSettingState
    extends State<_MemoryGameReminderSetting> {
  TimeOfDay? _time;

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
    if (hour != null && minute != null) {
      setState(() => _time = TimeOfDay(hour: hour, minute: minute));
    }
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
  Widget build(BuildContext context) => _SettingsTile(
        icon: Icons.schedule_rounded,
        color: Theme.of(context).colorScheme.primary,
        title: 'Hafıza oyunu hatırlatması',
        subtitle: _time == null
            ? 'Her gün oynama saatini belirle'
            : 'Her gün saat ${_time!.format(context)}',
        onTap: _editTime,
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
                color: color.withValues(alpha: .13),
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
