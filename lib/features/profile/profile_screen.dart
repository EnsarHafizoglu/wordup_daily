import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'dart:io';
import '../../app/providers.dart';
import '../../core/services/daily_word_widget_service.dart';
import '../../core/services/memory_game_reminder_service.dart';
import '../../core/theme/app_theme.dart';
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
                          const _ProfileSectionLabel('GÜNLÜK DÜZEN'),
                          const SizedBox(height: 8),
                          _DailyGoalCard(
                            goal: profile.dailyGoal,
                            completed: todayCount,
                            onSave: (goal) =>
                                _saveProfile(context, ref, dailyGoal: goal),
                          ),
                          const SizedBox(height: 14),
                          const _ProfileSectionLabel('HESAP'),
                          const SizedBox(height: 8),
                          _SettingsCard(children: [
                            _SettingsTile(
                              icon: Icons.alternate_email_rounded,
                              color: Theme.of(context).colorScheme.primary,
                              title: 'Kullanıcı adı',
                              subtitle: profile.username == null
                                  ? 'Henüz seçmedin, dokun ve seç'
                                  : '@${profile.username}',
                              onTap: () => _editUsername(
                                  context, ref, profile.username ?? ''),
                            ),
                            const _TileDivider(),
                            if (user?.isAnonymous ?? false)
                              _SettingsTile(
                                icon: Icons.shield_outlined,
                                color: AppTheme.teal,
                                title: 'Hesabını koru',
                                subtitle: user?.newEmail?.isNotEmpty == true
                                    ? '${user!.newEmail} doğrulanmayı bekliyor'
                                    : 'E-posta ekle, başka cihazda da devam et',
                                onTap: () => _protectAccount(context, ref),
                              )
                            else
                              _SettingsTile(
                                icon: Icons.lock_outline_rounded,
                                color: AppTheme.teal,
                                title: 'Şifre belirle',
                                subtitle:
                                    'E-postanla başka cihazdan giriş yapabilmen için',
                                onTap: () => _setPassword(context, ref),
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
                            _SettingsTile(
                              icon: Icons.grid_view_rounded,
                              color: Theme.of(context).colorScheme.secondary,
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
                            _ThemeSetting(
                              themeMode: themeMode,
                              onChanged: (mode) => _setThemeMode(ref, mode),
                            ),
                            const _TileDivider(),
                            _SettingsTile(
                              icon: Icons.phone_android_rounded,
                              color: Theme.of(context).colorScheme.primary,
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
                          const SizedBox(height: 18),
                          Center(
                            child: Text(
                              'WordUp Daily · $_appVersionLabel',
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
      'theme_mode',
      mode == ThemeMode.dark ? 'dark' : 'light',
    );
    await DailyWordWidgetService.updateThemeMode(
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

  /// Anonim hesabı e-postaya bağlar. Doğrulamadan sonra kullanıcı kimliği
  /// değişmez; tüm ilerleme aynı hesapta kalır.
  Future<void> _protectAccount(BuildContext context, WidgetRef ref) async {
    final authRepo = ref.read(authRepositoryProvider);
    final pendingEmail = ref.read(currentUserProvider)?.newEmail;
    if (pendingEmail != null && pendingEmail.isNotEmpty) {
      final user = await authRepo.refreshUser();
      if (!context.mounted) return;
      if (user != null && !user.isAnonymous) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('E-postan doğrulandı. Şimdi bir şifre belirleyebilirsin.'),
          ),
        );
        await _setPassword(context, ref);
        return;
      }
    }
    if (!context.mounted) return;
    final sentTo = await showDialog<String>(
      context: context,
      builder: (_) => _FieldDialog(
        title: 'Hesabını koru',
        label: 'E-posta',
        initialValue: pendingEmail ?? '',
        prefixIcon: Icons.email_outlined,
        keyboardType: TextInputType.emailAddress,
        submitLabel: 'Doğrulama gönder',
        description: 'Şu an hesabın sadece bu cihazda. E-posta eklersen '
            'telefonunu değiştirsen de ilerlemen kaybolmaz. Adresine bir '
            'doğrulama bağlantısı göndereceğiz.',
        validator: (value) {
          final email = value.trim();
          if (email.isEmpty) return 'E-posta gerekli';
          if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
            return 'Geçerli bir e-posta gir';
          }
          return null;
        },
        onSubmit: (value) async {
          try {
            await authRepo.linkEmail(value);
            return null;
          } on AuthException catch (e) {
            final message = e.message.toLowerCase();
            if (message.contains('already') || e.code == 'email_exists') {
              return 'Bu e-postayla zaten bir hesap var. O hesaba giriş '
                  'yapmak için çıkış yapıp "E-postayla giriş yap"ı kullan.';
            }
            if (message.contains('rate limit')) {
              return 'Çok fazla deneme yapıldı. Biraz sonra tekrar dene.';
            }
            return 'E-posta eklenemedi. Adresi kontrol edip tekrar dene.';
          } catch (_) {
            return 'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.';
          }
        },
        resultOnSuccess: (value) => value.trim(),
      ),
    );
    if (sentTo == null || !context.mounted) return;
    await authRepo.refreshUser();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Text(
            '$sentTo adresine doğrulama bağlantısı gönderdik. Bağlantıyı açtıktan '
            'sonra buraya dönüp "Hesabını koru"ya tekrar dokun.'),
      ),
    );
  }

  Future<void> _setPassword(BuildContext context, WidgetRef ref) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _FieldDialog(
        title: 'Şifre belirle',
        label: 'Yeni şifre',
        prefixIcon: Icons.lock_outline_rounded,
        obscure: true,
        confirmLabel: 'Şifreyi tekrar gir',
        description:
            'Başka bir cihazda e-postan ve bu şifreyle giriş yapabilirsin.',
        validator: (value) =>
            value.length < 6 ? 'Şifre en az 6 karakter olmalı' : null,
        onSubmit: (value) async {
          try {
            await ref.read(authRepositoryProvider).setPassword(value);
            return null;
          } on AuthException catch (e) {
            final message = e.message.toLowerCase();
            if (message.contains('same')) {
              return 'Yeni şifre eskisinden farklı olmalı.';
            }
            if (message.contains('weak') || message.contains('at least')) {
              return 'Daha güçlü bir şifre seç.';
            }
            return 'Şifre kaydedilemedi. Biraz sonra tekrar dene.';
          } catch (_) {
            return 'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.';
          }
        },
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Şifren kaydedildi.')),
      );
    }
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
    final isAnonymous = ref.read(currentUserProvider)?.isAnonymous ?? false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: context.appSurface,
        title: Text(isAnonymous ? 'İlerlemen kaybolabilir' : 'Çıkış yap'),
        content: Text(isAnonymous
            ? 'Hesabına henüz e-posta eklemedin. Çıkış yaparsan bu hesaba ve '
                'ilerlemene bir daha ulaşamazsın. Önce Profilim > Hesabını '
                'koru ile e-posta eklemeni öneririz.'
            : 'Hesabından çıkış yapmak istiyor musun?'),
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
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.primaryDark, AppTheme.primary],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryDark.withValues(alpha: .18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(19),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: .22)),
                ),
                child: Text(initial,
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w900)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 2),
                    Text(email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: .76),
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
                  backgroundColor: Colors.white.withValues(alpha: .14),
                  foregroundColor: Colors.white,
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
                    onDark: true,
                    onTap: onEditLevel),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ProfileStat(
                  label: 'SERİ',
                  value: '$streak gün',
                  icon: Icons.local_fire_department_rounded,
                  onDark: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ProfileStat(
                    label: 'BUGÜN',
                    value: '$todayCount/$dailyGoal',
                    onDark: true),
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
    this.onDark = false,
  });

  final String label;
  final String value;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool onDark;

  @override
  Widget build(BuildContext context) => Material(
        color: onDark
            ? Colors.white.withValues(alpha: .12)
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
                            : context.appOnSurfaceVariant,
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
                        color: onDark ? Colors.white : context.appOnSurface,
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
                                      ? Theme.of(context).colorScheme.primary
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

class _DailyGoalCard extends StatefulWidget {
  const _DailyGoalCard({
    required this.goal,
    required this.completed,
    required this.onSave,
  });

  final int goal;
  final int completed;
  final Future<bool> Function(int) onSave;

  @override
  State<_DailyGoalCard> createState() => _DailyGoalCardState();
}

class _DailyGoalCardState extends State<_DailyGoalCard> {
  late int _draftGoal;
  int? _savedGoalAwaitingRefresh;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _draftGoal = widget.goal;
  }

  @override
  void didUpdateWidget(covariant _DailyGoalCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.goal != oldWidget.goal) {
      if (_savedGoalAwaitingRefresh == widget.goal ||
          oldWidget.goal == _draftGoal) {
        _draftGoal = widget.goal;
        _savedGoalAwaitingRefresh = null;
      }
    }
  }

  Future<void> _save() async {
    final savedGoal = _savedGoalAwaitingRefresh ?? widget.goal;
    if (_saving || _draftGoal == savedGoal) return;
    final goalToSave = _draftGoal;
    setState(() => _saving = true);
    final saved = await widget.onSave(goalToSave);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (saved) {
        _draftGoal = goalToSave;
        _savedGoalAwaitingRefresh = goalToSave;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final savedGoal = _savedGoalAwaitingRefresh ?? widget.goal;
    final dirty = _draftGoal != savedGoal;
    final progress = (widget.completed / _draftGoal).clamp(0.0, 1.0).toDouble();
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.appOutline),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Günlük kelime hedefi',
                        style: TextStyle(
                            color: context.appOnSurface,
                            fontWeight: FontWeight.w900,
                            fontSize: 14)),
                    const SizedBox(height: 2),
                    Text('Yaklaşık 5 dk / gün',
                        style: TextStyle(
                            color: context.appOnSurfaceVariant, fontSize: 10)),
                  ],
                ),
              ),
              IconButton.filledTonal(
                onPressed: _draftGoal <= 1 || _saving
                    ? null
                    : () => setState(() => _draftGoal--),
                icon: const Icon(Icons.remove_rounded),
                style: IconButton.styleFrom(
                  minimumSize: const Size(42, 42),
                  backgroundColor: context.appSurfaceVariant,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text('$_draftGoal',
                    style: TextStyle(
                        color: context.appOnSurface,
                        fontSize: 22,
                        fontWeight: FontWeight.w900)),
              ),
              IconButton.filled(
                onPressed: _draftGoal >= 30 || _saving
                    ? null
                    : () => setState(() => _draftGoal++),
                icon: const Icon(Icons.add_rounded),
                style: IconButton.styleFrom(
                  minimumSize: const Size(42, 42),
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: context.appSurfaceVariant,
              valueColor: AlwaysStoppedAnimation(scheme.primary),
            ),
          ),
          const SizedBox(height: 7),
          Align(
            alignment: Alignment.centerLeft,
            child: Text('Bugün ${widget.completed} kelime tamamlandı',
                style: TextStyle(
                    color: context.appOnSurfaceVariant, fontSize: 10)),
          ),
          if (dirty) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_rounded, size: 18),
                label: Text(_saving ? 'Kaydediliyor' : 'Hedefi kaydet'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ThemeSetting extends StatelessWidget {
  const _ThemeSetting({required this.themeMode, required this.onChanged});

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = themeMode == ThemeMode.dark;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              selected ? Icons.dark_mode_rounded : Icons.wb_sunny_rounded,
              color: scheme.primary,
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
                  activeColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                ),
                _ThemeChoice(
                  label: 'Koyu',
                  icon: Icons.nightlight_round,
                  selected: selected,
                  onTap: () => onChanged(ThemeMode.dark),
                  activeColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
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
              color:
                  Theme.of(context).colorScheme.primary.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.schedule_rounded,
                color: Theme.of(context).colorScheme.primary, size: 20),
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
