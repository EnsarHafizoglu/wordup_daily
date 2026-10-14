// lib/features/profile/profile_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);
    final statsAsync = ref.watch(userStatsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Seviyem'),
        actions: [
          TextButton.icon(
            onPressed: () => _signOut(context, ref),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Çıkış'),
            style: TextButton.styleFrom(foregroundColor: AppTheme.error),
          ),
        ],
      ),
      body: profileAsync.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: AppTheme.primary)),
        error: (e, _) => Center(
          child: Text('Profil yüklenemedi: $e',
              style: const TextStyle(color: AppTheme.error)),
        ),
        data: (profile) {
          if (profile == null) return const SizedBox();
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'WORDUP DAILY',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                ),
                const SizedBox(height: 6),
                Text('Seviyen ve ilerlemen',
                    style: Theme.of(context).textTheme.headlineLarge),
                const SizedBox(height: 18),
                _buildLevelCard(context, profile.level),
                const SizedBox(height: 18),
                statsAsync.when(
                  loading: () =>
                      const CircularProgressIndicator(color: AppTheme.primary),
                  error: (_, __) => const SizedBox(),
                  data: (stats) => _buildStatsRow(stats),
                ),
                const SizedBox(height: 22),
                Text('${profile.level} ne anlatır?',
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.bgCard,
                    border: Border.all(color: AppTheme.border),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _levelDescription(profile.level),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(height: 24),
                _buildSettingsSection(
                    context, profile.level, profile.dailyGoal),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildLevelCard(BuildContext context, String level) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.accentLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TAHMİNİ SEVİYEN',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppTheme.accentDark,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                ),
                Text(
                  level,
                  style: Theme.of(context).textTheme.displayLarge?.copyWith(
                        color: AppTheme.accentDark,
                        fontSize: 44,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                Text(
                  'İngilizce yolculuğuna buradan devam et.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const Icon(Icons.eco_outlined, color: AppTheme.accentDark, size: 28),
        ],
      ),
    );
  }

  String _levelDescription(String level) => switch (level) {
        'A1' =>
          'Kendini tanıtabilir, basit sorular sorabilir ve günlük temel ifadeleri anlayabilirsin.',
        'A2' =>
          'Günlük konularda kısa konuşmaları anlayabilir ve alışılmış durumlarda iletişim kurabilirsin.',
        'B1' =>
          'Seyahat, iş ve günlük yaşam gibi tanıdık konularda kendini anlaşılır biçimde ifade edebilirsin.',
        'B2' =>
          'Daha karmaşık metinleri anlayabilir, görüşlerini akıcı ve ayrıntılı biçimde aktarabilirsin.',
        'C1' =>
          'Uzun ve zorlu içerikleri anlayabilir, dili sosyal ve profesyonel ortamlarda esnek kullanabilirsin.',
        _ =>
          'Zorlayıcı metinleri anlayabilir, anlamın ince ayrıntılarını ayırt ederek akıcı iletişim kurabilirsin.',
      };

  Widget _buildStatsRow(Map<String, int> stats) {
    return Row(
      children: [
        _StatChip(
            label: 'Toplam',
            value: stats['total'] ?? 0,
            color: AppTheme.primary),
        const SizedBox(width: 8),
        _StatChip(
            label: 'Öğrenildi',
            value: stats['mastered'] ?? 0,
            color: AppTheme.success),
        const SizedBox(width: 8),
        _StatChip(
            label: 'Devam',
            value: stats['learning'] ?? 0,
            color: AppTheme.accent),
      ],
    ).animate().fadeIn(delay: 400.ms, duration: 500.ms);
  }

  Widget _buildSettingsSection(
      BuildContext context, String level, int dailyGoal) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: [
          _SettingsTile(
            icon: Icons.bar_chart_rounded,
            iconColor: AppTheme.primary,
            title: 'CEFR Seviyem',
            subtitle: level,
            onTap: () {},
          ),
          const Divider(height: 1, color: AppTheme.border),
          _SettingsTile(
            icon: Icons.flag_rounded,
            iconColor: AppTheme.warning,
            title: 'Günlük Hedef',
            subtitle: '$dailyGoal kelime',
            onTap: () {},
          ),
          const Divider(height: 1, color: AppTheme.border),
          _SettingsTile(
            icon: Icons.info_outline_rounded,
            iconColor: AppTheme.textSecondary,
            title: 'Uygulama Sürümü',
            subtitle: AppConstants.appVersion,
            onTap: null,
          ),
        ],
      ),
    )
        .animate()
        .fadeIn(delay: 500.ms, duration: 500.ms)
        .slideY(begin: 0.2, end: 0);
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.bgCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Çıkış Yap',
            style: TextStyle(color: AppTheme.textPrimary)),
        content: const Text(
          'Hesabından çıkmak istediğinden emin misin?',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal',
                style: TextStyle(color: AppTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Çıkış Yap',
                style: TextStyle(color: AppTheme.error)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ref.read(authRepositoryProvider).signOut();
      if (context.mounted) context.go('/auth');
    }
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final int value;
  final Color color;

  const _StatChip(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: TextStyle(
                color: color,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style:
                  const TextStyle(color: AppTheme.textSecondary, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _SettingsTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: iconColor, size: 22),
      ),
      title: Text(title,
          style: const TextStyle(
              color: AppTheme.textPrimary, fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle,
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
      trailing: onTap != null
          ? const Icon(Icons.chevron_right_rounded, color: AppTheme.textMuted)
          : null,
      onTap: onTap,
    );
  }
}
