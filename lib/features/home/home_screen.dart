import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/daily_featured.dart';
import '../../data/repositories/daily_review_repository.dart';
import '../../data/models/vocabulary_word.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final studied = ref.watch(todayStudiedWordCountProvider).valueOrNull ?? 0;
    final streak = ref.watch(dailyStudyStreakProvider).valueOrNull;
    final counts = ref.watch(wordGroupCountsProvider).valueOrNull;
    final featured = ref.watch(dailyFeaturedProvider).valueOrNull;
    final goal = profile?.dailyGoal ?? 10;
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Günaydın'
        : hour < 18
            ? 'İyi günler'
            : 'İyi akşamlar';
    final name = profile?.firstName.trim() ?? '';
    final userLevel = profile?.level ?? 'A1';
    final accent = _accent(context);
    final hasSession =
        ref.watch(unfinishedStudySessionProvider).valueOrNull != null;

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: accent,
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text('WordUp Daily',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w900)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: context.appSurface,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(userLevel,
                                  style: TextStyle(
                                      color: accent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                name.isEmpty
                                    ? '$greeting 👋'
                                    : '$greeting, $name',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text('Bugün $goal kelimeyle başlayalım.',
                            style: TextStyle(
                                color: context.appOnSurfaceVariant,
                                fontSize: 13)),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 0),
                  sliver: SliverToBoxAdapter(
                    child: _GoalHero(
                      studied: studied,
                      goal: goal,
                      accent: accent,
                      buttonLabel: hasSession
                          ? 'Kaldığın yerden devam et'
                          : 'Çalışmaya Başla',
                      onStart: () => context
                          .go(hasSession ? '/learn?resume=true' : '/learn'),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 0),
                  sliver: SliverToBoxAdapter(
                    child: _WeeklyStreakStrip(
                      streakCount: streak?.count ?? 0,
                      completedDays: streak?.studyDateKeys ?? const {},
                      onOpenHistory: () => context.push('/history'),
                      onSelectDate: (date) => context.push(
                        '/history?date=${DailyReviewRepository.dateKey(date)}',
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 0),
                  sliver: SliverToBoxAdapter(
                    child: _TodayContent(
                      featured: featured,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 25, 22, 28),
                  sliver: SliverToBoxAdapter(
                    child: _QuickAccess(
                      reviewCount: counts?['review'],
                      onReview: () => context.go('/learn?mode=review'),
                      onMemory: () => context.go('/evening-test'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Color _accent(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? Theme.of(context).colorScheme.tertiary
        : AppTheme.teal;

class _WeeklyStreakStrip extends StatelessWidget {
  const _WeeklyStreakStrip({
    required this.streakCount,
    required this.completedDays,
    required this.onOpenHistory,
    required this.onSelectDate,
  });

  final int streakCount;
  final Set<String> completedDays;
  final VoidCallback onOpenHistory;
  final ValueChanged<DateTime> onSelectDate;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final monday =
        DateTime(today.year, today.month, today.day - today.weekday + 1);
    const days = ['P', 'S', 'Ç', 'P', 'C', 'C', 'P'];
    final accent = _accent(context);
    return Material(
      color: context.appSurface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onOpenHistory,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Icon(Icons.local_fire_department_rounded,
                  color: accent, size: 17),
              const SizedBox(width: 5),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('SERİ',
                      style: TextStyle(
                          color: context.appOnSurfaceMuted,
                          fontSize: 8,
                          fontWeight: FontWeight.w800)),
                  Text('$streakCount gün',
                      style: TextStyle(
                          color: context.appOnSurface,
                          fontSize: 11,
                          fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(
                    7,
                    (index) {
                      final date = monday.add(Duration(days: index));
                      final key = DailyReviewRepository.dateKey(date);
                      final isToday = date.year == today.year &&
                          date.month == today.month &&
                          date.day == today.day;
                      final done = completedDays.contains(key);
                      return Semantics(
                        button: true,
                        label:
                            '${date.day}.${date.month}. tarihinde çalışmaları gör',
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => onSelectDate(date),
                          child: SizedBox(
                            width: 30,
                            height: 34,
                            child: Center(
                              child: Container(
                                width: 25,
                                height: 25,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: done ? accent : Colors.transparent,
                                  border: Border.all(
                                    color: isToday || done
                                        ? accent
                                        : context.appOutline,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: done
                                    ? Icon(
                                        Icons.check_rounded,
                                        color: Theme.of(context).brightness ==
                                                Brightness.dark
                                            ? const Color(0xFF10251F)
                                            : Colors.white,
                                        size: 15,
                                      )
                                    : Text(
                                        days[index],
                                        style: TextStyle(
                                          color: isToday
                                              ? accent
                                              : context.appOnSurfaceVariant,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoalHero extends StatelessWidget {
  const _GoalHero({
    required this.studied,
    required this.goal,
    required this.accent,
    required this.buttonLabel,
    required this.onStart,
  });

  final int studied;
  final int goal;
  final Color accent;
  final String buttonLabel;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final progress =
        goal <= 0 ? 0.0 : (studied / goal).clamp(0.0, 1.0).toDouble();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF202B32) : context.appSurface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('$studied',
                  style: TextStyle(
                      color: context.appOnSurface,
                      fontSize: 36,
                      height: 1,
                      fontWeight: FontWeight.w900)),
              Padding(
                padding: const EdgeInsets.only(left: 6, bottom: 3),
                child: Text('/$goal kelime',
                    style: TextStyle(
                        color: context.appOnSurfaceVariant,
                        fontSize: 14,
                        fontWeight: FontWeight.w600)),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  'YAKLAŞIK ${((goal - studied).clamp(0, goal) / 2).ceil()} DK',
                  style: TextStyle(
                      color: context.appOnSurfaceMuted,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: context.appOnSurface.withValues(alpha: .12),
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: FilledButton(
              onPressed: onStart,
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor:
                    isDark ? const Color(0xFF10251F) : Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15)),
                textStyle:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              child: Text(
                  studied > 0 || buttonLabel == 'Kaldığın yerden devam et'
                      ? 'Çalışmaya devam et'
                      : 'Çalışmaya başla'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayContent extends StatelessWidget {
  const _TodayContent({required this.featured});

  final DailyFeaturedContent? featured;

  @override
  Widget build(BuildContext context) {
    final content = featured;
    final cards = <Widget>[];
    if (content != null) {
      if (content.word != null) {
        cards.add(_ContentCard.fromWord(
          label: 'KELİME',
          word: content.word!,
          icon: Icons.translate_rounded,
          onTap: () => context
              .push('/learn?wordId=${Uri.encodeComponent(content.word!.id)}'),
        ));
      }
      if (content.fixedPhrase != null) {
        cards.add(_ContentCard.fromWord(
          label: 'KALIPLAŞMIŞ CÜMLE',
          word: content.fixedPhrase!,
          icon: Icons.link_rounded,
          onTap: () => context.push(
              '/learn?wordId=${Uri.encodeComponent(content.fixedPhrase!.id)}'),
        ));
      }
      if (content.dialogue != null) {
        final dialogue = content.dialogue!;
        cards.add(_ContentCard.notice(
          label: 'DİYALOG',
          title: dialogue.titleEn,
          subtitle: '',
          level: dialogue.level,
          icon: Icons.forum_outlined,
          onTap: () =>
              context.push('/dialogues/${Uri.encodeComponent(dialogue.id)}'),
        ));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Bugünün içeriği',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 8),
        if (cards.isEmpty)
          SizedBox(
            height: 120,
            child: Center(
              child: Text('İçerikler yükleniyor…',
                  style: TextStyle(color: context.appOnSurfaceVariant)),
            ),
          )
        else
          Column(
            children: [
              for (var index = 0; index < cards.length; index++) ...[
                SizedBox(height: 48, child: cards[index]),
                if (index != cards.length - 1) const SizedBox(height: 8),
              ],
            ],
          ),
      ],
    );
  }
}

class _ContentCard extends StatelessWidget {
  const _ContentCard({
    required this.label,
    required this.title,
    required this.subtitle,
    required this.level,
    required this.icon,
    required this.onTap,
  });

  factory _ContentCard.fromWord({
    required String label,
    required VocabularyWord word,
    required IconData icon,
    required VoidCallback onTap,
  }) =>
      _ContentCard(
        label: label,
        title: word.word,
        subtitle: '',
        level: word.level,
        icon: icon,
        onTap: onTap,
      );

  factory _ContentCard.notice({
    required String label,
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
    String? level,
  }) =>
      _ContentCard(
        label: label,
        title: title,
        subtitle: subtitle,
        level: level,
        icon: icon,
        onTap: onTap,
      );

  final String label;
  final String title;
  final String subtitle;
  final String? level;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.appSurface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: context.appBackground,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 16, color: context.appOnSurfaceVariant),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: context.appOnSurfaceVariant,
                                  fontSize: 8,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: .5)),
                        ),
                        if (level != null)
                          Text(level!,
                              style: TextStyle(
                                  color: context.appOnSurfaceMuted,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800)),
                      ],
                    ),
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.appOnSurface,
                            fontSize: 13,
                            fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              if (subtitle.isNotEmpty) ...[
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(subtitle,
                        maxLines: 1,
                        textAlign: TextAlign.end,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.appOnSurfaceVariant, fontSize: 10)),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAccess extends StatelessWidget {
  const _QuickAccess({
    required this.reviewCount,
    required this.onReview,
    required this.onMemory,
  });

  final int? reviewCount;
  final VoidCallback onReview;
  final VoidCallback onMemory;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
                child: _QuickItem(
                    label: 'kelime tekrar\nbekliyor',
                    count: reviewCount?.toString() ?? '—',
                    onTap: onReview)),
            const SizedBox(width: 10),
            Expanded(
                child: _QuickItem(
                    label: 'Hafıza oyunu',
                    icon: Icons.extension_rounded,
                    onTap: onMemory)),
          ],
        ),
      ],
    );
  }
}

class _QuickItem extends StatelessWidget {
  const _QuickItem(
      {required this.label, this.count, this.icon, required this.onTap});

  final String label;
  final String? count;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.appSurface,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: SizedBox(
          height: 58,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                if (icon == null) ...[
                  Text(count!,
                      style: TextStyle(
                          color: _accent(context),
                          fontSize: 21,
                          fontWeight: FontWeight.w900)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(label,
                          style: TextStyle(
                              color: context.appOnSurface,
                              fontSize: 10,
                              height: 1.15,
                              fontWeight: FontWeight.w700))),
                ] else ...[
                  Icon(icon, color: _accent(context), size: 19),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: context.appOnSurface,
                              fontSize: 10,
                              fontWeight: FontWeight.w700))),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
