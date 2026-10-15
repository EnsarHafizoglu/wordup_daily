import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const _groups = [
    (
      key: 'review',
      title: 'Tekrar',
      icon: Icons.replay_rounded,
      color: AppTheme.coral
    ),
    (
      key: 'learned',
      title: 'Öğrenilen',
      icon: Icons.check_circle_outline_rounded,
      color: AppTheme.teal
    ),
    (
      key: 'new',
      title: 'Yeni',
      icon: Icons.auto_awesome_rounded,
      color: AppTheme.primary
    ),
    (
      key: 'daily',
      title: 'Bugün',
      icon: Icons.today_rounded,
      color: AppTheme.amber
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);
    final todayCountAsync = ref.watch(todayStudyCountProvider);
    final streakAsync = ref.watch(dailyStudyStreakProvider);
    final groupCountsAsync = ref.watch(wordGroupCountsProvider);
    final profile = profileAsync.valueOrNull;
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Günaydın'
        : hour < 18
            ? 'İyi günler'
            : 'İyi akşamlar';
    final firstName = profile?.firstName.trim() ?? '';
    final todayCount = todayCountAsync.valueOrNull ?? 0;
    final streak = streakAsync.valueOrNull;
    final dailyGoal = profile?.dailyGoal ?? 10;
    return Scaffold(
      backgroundColor: AppTheme.bgLight,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'WordUp Daily',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    Text(
                      firstName.isEmpty
                          ? '$greeting 👋'
                          : '$greeting, $firstName 👋',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ],
                ).animate().fadeIn(duration: 350.ms),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Günlük hedefin',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 9),
                    _StatsRow(
                      dailyGoal: dailyGoal,
                      todayStudyCount: todayCount,
                      streakCount: streak?.count ?? 0,
                      studiedToday: streak?.studiedToday ?? false,
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Bugün ne çalışalım?',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    const Text(
                      'Bir bölüme dokun, kelime listeni aç.',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth < 10) {
                          return const SizedBox.shrink();
                        }
                        final tileWidth = (constraints.maxWidth - 10) / 2;
                        return groupCountsAsync.when(
                          loading: () => Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: _groups
                                .map((group) => SizedBox(
                                      width: tileWidth,
                                      child: _GroupTile(
                                        group: group,
                                        count: null,
                                        onTap: () => context
                                            .go('/words?group=${group.key}'),
                                      ),
                                    ))
                                .toList(),
                          ),
                          error: (_, __) => Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: _groups
                                .map((group) => SizedBox(
                                      width: tileWidth,
                                      child: _GroupTile(
                                        group: group,
                                        count: null,
                                        onTap: () => context
                                            .go('/words?group=${group.key}'),
                                      ),
                                    ))
                                .toList(),
                          ),
                          data: (counts) => Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: _groups
                                .map((group) => SizedBox(
                                      width: tileWidth,
                                      child: _GroupTile(
                                        group: group,
                                        count: counts[group.key] ?? 0,
                                        onTap: () => context
                                            .go('/words?group=${group.key}'),
                                      ),
                                    ))
                                .toList(),
                          ),
                        );
                      },
                    ),
                  ],
                ).animate().fadeIn(delay: 100.ms, duration: 350.ms),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 8),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.go('/learn'),
                        icon: const Icon(Icons.school_outlined),
                        label: const Text('Bugünkü çalışmanı yap'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.go('/evening-test'),
                        icon: const Icon(Icons.extension_rounded),
                        label: const Text('Pekiştirme oyunu'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupTile extends StatelessWidget {
  const _GroupTile(
      {required this.group, required this.count, required this.onTap});

  final ({String key, String title, IconData icon, Color color}) group;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.bgCard,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          height: 88,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: group.color.withValues(alpha: 0.22)),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: group.color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(group.icon, color: group.color, size: 21),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(group.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary)),
                    const SizedBox(height: 2),
                    Text(count?.toString() ?? '—',
                        style: TextStyle(
                            color: group.color,
                            fontSize: 17,
                            height: 1,
                            fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  color: group.color.withValues(alpha: 0.75), size: 19),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({
    required this.dailyGoal,
    required this.todayStudyCount,
    required this.streakCount,
    required this.studiedToday,
  });

  final int dailyGoal;
  final int todayStudyCount;
  final int streakCount;
  final bool studiedToday;

  @override
  Widget build(BuildContext context) {
    final progress = dailyGoal <= 0
        ? 0.0
        : (todayStudyCount / dailyGoal).clamp(0.0, 1.0).toDouble();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.amber.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.local_fire_department_rounded,
                    color: AppTheme.amber, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$streakCount günlük seri',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(
                      studiedToday
                          ? 'Bugünkü çalışman serini korudu.'
                          : streakCount > 0
                              ? 'Bugün bir kelime çalış, serin devam etsin.'
                              : 'Bugün bir kelimeyle yeni bir seri başlat.',
                      style: const TextStyle(
                          color: AppTheme.textSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Yeni kelime hedefi',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
              Text('$todayStudyCount / $dailyGoal',
                  style: const TextStyle(
                      color: AppTheme.primary, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: AppTheme.bgSurface,
              valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.teal),
              minHeight: 7,
            ),
          ),
        ],
      ),
    );
  }
}
