// lib/features/home/home_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);
    final statsAsync = ref.watch(userStatsProvider);
    final dueAsync = ref.watch(dueWordsProvider);

    return Scaffold(
      body: Container(
        color: AppTheme.bgLight,
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              // Header
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 0),
                  child: profileAsync.when(
                    loading: () => _buildHeaderSkeleton(),
                    error: (_, __) => const SizedBox(),
                    data: (profile) => _buildHeader(
                        context, profile?.firstName ?? 'Kullanıcı'),
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 25, 22, 0),
                  child: _buildIntroduction(context),
                ),
              ),

              // Başlangıç seviyesi
              SliverToBoxAdapter(
                child: profileAsync.when(
                  loading: () => _buildSkeletonCard(),
                  error: (_, __) => const SizedBox(),
                  data: (profile) => dueAsync.when(
                    loading: () => _buildSkeletonCard(),
                    error: (_, __) => Padding(
                      padding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
                      child:
                          _buildDailyCard(context, profile?.level ?? 'A1', 0),
                    ),
                    data: (dueWords) => Padding(
                      padding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
                      child: _buildDailyCard(
                        context,
                        profile?.level ?? 'A1',
                        dueWords.length,
                      ),
                    ),
                  ),
                ),
              ),

              // İstatistikler
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 26, 22, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('İlerlemen',
                          style: Theme.of(context).textTheme.headlineMedium),
                      const SizedBox(height: 12),
                      statsAsync.when(
                        loading: () => _buildStatsSkeleton(),
                        error: (_, __) => const SizedBox(),
                        data: (stats) => _buildStatsGrid(context, stats),
                      ),
                    ],
                  ),
                ),
              ),

              // Hızlı Eylemler
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 26, 22, 30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Keşfet',
                          style: Theme.of(context).textTheme.headlineMedium),
                      const SizedBox(height: 12),
                      _buildQuickActions(context),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIntroduction(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'HER GÜN BİR ADIM',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppTheme.primary,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
        ),
        const SizedBox(height: 8),
        Text(
          'Biraz zaman ayır.\nYeni bir başlangıç yap.',
          style: Theme.of(context).textTheme.displayMedium?.copyWith(
                fontSize: 30,
                height: 1.08,
              ),
        ),
        const SizedBox(height: 8),
        Text(
          'Kısa ve düzenli çalışmalarla İngilizceni her gün biraz daha geliştir.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: 168,
            width: double.infinity,
            child: Image.network(
              'https://images.unsplash.com/photo-1544717305-2782549b5136?auto=format&fit=crop&w=1200&q=85',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                color: AppTheme.accentLight,
                alignment: Alignment.center,
                child: const Icon(
                  Icons.auto_stories_rounded,
                  color: AppTheme.accentDark,
                  size: 48,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => context.go('/test'),
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            iconAlignment: IconAlignment.end,
            label: const Text('Seviyeni keşfet'),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '3–5 dakika  ·  Kendi temponda',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, String firstName) {
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Günaydın'
        : hour < 18
            ? 'İyi günler'
            : 'İyi akşamlar';

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'WordUp Daily',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              Text(
                firstName.isEmpty
                    ? 'Günlük İngilizce pratiğin'
                    : '$greeting, $firstName',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        TextButton.icon(
          onPressed: () => context.go('/profile'),
          icon: const Icon(Icons.person_outline_rounded, size: 18),
          label: const Text('Hesap'),
        ),
      ],
    );
  }

  Widget _buildDailyCard(BuildContext context, String level, int dueCount) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.accentLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          Text(
            level,
            style: Theme.of(context).textTheme.displayMedium?.copyWith(
                  color: AppTheme.accentDark,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Başlangıç noktan',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  dueCount == 0
                      ? 'Her gün biraz daha ilerle.'
                      : '$dueCount kelime tekrar bekliyor.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Seviyem',
            onPressed: () => context.go('/profile'),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid(BuildContext context, Map<String, int> stats) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          _MetricCell(label: 'Toplam', value: stats['total'] ?? 0),
          const _MetricDivider(),
          _MetricCell(label: 'Öğrenildi', value: stats['mastered'] ?? 0),
          const _MetricDivider(),
          _MetricCell(label: 'Devam', value: stats['learning'] ?? 0),
        ],
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _QuickActionCard(
            icon: Icons.menu_book_rounded,
            label: 'Kelime arşivi',
            color: AppTheme.accentDark,
            onTap: () => context.go('/words'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _QuickActionCard(
            icon: Icons.bolt_rounded,
            label: 'Günlük çalışma',
            color: AppTheme.primary,
            onTap: () => context.go('/learn'),
          ),
        ),
      ],
    );
  }

  Widget _buildHeaderSkeleton() {
    return Container(height: 60, color: Colors.transparent);
  }

  Widget _buildSkeletonCard() {
    return Container(
      height: 160,
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(24),
      ),
    ).animate(onPlay: (c) => c.repeat()).shimmer(
          duration: 1500.ms,
          color: AppTheme.bgCardLight,
        );
  }

  Widget _buildStatsSkeleton() {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.6,
      children: List.generate(
        4,
        (i) => Container(
          decoration: BoxDecoration(
            color: AppTheme.bgCard,
            borderRadius: BorderRadius.circular(16),
          ),
        ).animate(onPlay: (c) => c.repeat()).shimmer(
              duration: 1500.ms,
              color: AppTheme.bgCardLight,
            ),
      ),
    );
  }
}

class _MetricCell extends StatelessWidget {
  final String label;
  final int value;

  const _MetricCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            '$value',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppTheme.primaryDark,
                  fontWeight: FontWeight.w800,
                ),
          ),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) => Container(
        height: 36,
        width: 1,
        color: AppTheme.border,
      );
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.bgCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 12),
            Text(
              label,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 600.ms, duration: 500.ms);
  }
}
