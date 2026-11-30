import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/daily_featured.dart';
import '../../data/repositories/daily_review_repository.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final studied = ref.watch(todayStudiedWordCountProvider).valueOrNull ?? 0;
    final streak = ref.watch(dailyStudyStreakProvider).valueOrNull;
    final featured = ref.watch(dailyFeaturedProvider).valueOrNull;
    final planAsync = ref.watch(dailyVocabularySessionPlanProvider);
    final plan = planAsync.valueOrNull;
    final goal = profile?.dailyGoal ?? 10;
    final goalComplete = studied >= goal;
    final dialoguePending = featured?.dialogue != null &&
        !(featured?.dialogueCompletedToday ?? false);
    final plannedDueCount = plan?.dueWordCount ?? 0;
    final dueCount = plan?.availableDueWordCount ?? 0;
    final planCount = plan?.wordCount ?? 0;
    final nextStep = !goalComplete
        ? planAsync.isLoading
            ? 'Günlük kelime seansın hazırlanıyor.'
            : planAsync.hasError
                ? 'Günlük plan yüklenemedi. Öğren bölümünden yeniden deneyebilirsin.'
                : planCount > 0
                    ? '$planCount kelime hazır${plannedDueCount > 0 ? ' · $plannedDueCount tekrar' : ''}.'
                    : 'Bugün için çalışılabilir kelime bulunamadı.'
        : dialoguePending
            ? 'Kelimeler tamamlandı. Sırada günün diyaloğu var.'
            : dueCount > 0
                ? 'Günlük hedef tamamlandı. $dueCount kelimenin tekrarı geldi.'
                : 'Günlük planın tamamlandı. İstersen ek çalışma yap.';
    final actionLabel = !goalComplete
        ? planAsync.isLoading
            ? 'Plan hazırlanıyor…'
            : planAsync.hasError
                ? 'Planı yeniden yükle'
                : planCount > 0
                    ? 'Planı başlat · $planCount kelime'
                    : 'Öğrenmeye geç'
        : dialoguePending
            ? 'Günün diyaloğunu aç'
            : dueCount > 0
                ? 'Tekrarları çalış · $dueCount'
                : 'Ek çalışma yap';
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Günaydın'
        : hour < 18
            ? 'İyi günler'
            : 'İyi akşamlar';
    final name = profile?.firstName.trim() ?? '';
    final userLevel = profile?.level ?? 'A1';
    final accent = _accent(context);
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
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFF718A7D),
                                    AppTheme.primaryDark,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        AppTheme.primary.withValues(alpha: .12),
                                    blurRadius: 9,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: const Icon(Icons.menu_book_rounded,
                                  color: Colors.white, size: 19),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text('WordUp Daily',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: -.3)),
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
                      hasDialogueTask: featured?.dialogue != null,
                      dialogueCompleted:
                          featured?.dialogueCompletedToday ?? false,
                      nextStep: nextStep,
                      actionLabel: actionLabel,
                      onStart: () {
                        if (!goalComplete) {
                          context.go('/learn');
                        } else if (dialoguePending) {
                          context.push(
                              '/dialogues/${Uri.encodeComponent(featured!.dialogue!.id)}');
                        } else if (dueCount > 0) {
                          context.go('/learn?mode=review');
                        } else {
                          context.go('/learn');
                        }
                      },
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
                      reviewCount: planAsync.isLoading || planAsync.hasError
                          ? null
                          : dueCount,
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
    const streakAccent = Color(0xFFE9924B);
    final todayCompleted = completedDays.contains(
      DailyReviewRepository.dateKey(today),
    );
    return Material(
      color: context.appSurface,
      borderRadius: BorderRadius.circular(18),
      elevation: 1.5,
      shadowColor: streakAccent.withValues(alpha: .14),
      child: InkWell(
        onTap: onOpenHistory,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFFFB45C), Color(0xFFE8753D)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: streakAccent.withValues(alpha: .28),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(Icons.local_fire_department_rounded,
                    color: Colors.white, size: 22),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('GÜN SERİSİ',
                      style: TextStyle(
                          color: context.appOnSurfaceMuted,
                          fontSize: 8,
                          letterSpacing: .35,
                          fontWeight: FontWeight.w900)),
                  Text('$streakCount gün',
                      style: TextStyle(
                          color: context.appOnSurface,
                          fontSize: 15,
                          height: 1.1,
                          fontWeight: FontWeight.w900)),
                  Text(
                    todayCompleted
                        ? 'Bugün tamamlandı'
                        : streakCount > 0
                            ? 'Serini koru'
                            : 'İlk gününü başlat',
                    style: TextStyle(
                        color: todayCompleted ? accent : streakAccent,
                        fontSize: 8,
                        fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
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
                                width: 24,
                                height: 28,
                                child: Center(
                                  child: Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: done
                                          ? streakAccent
                                          : Colors.transparent,
                                      border: Border.all(
                                        color: isToday || done
                                            ? streakAccent
                                            : context.appOutline,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: done
                                        ? Icon(
                                            Icons.check_rounded,
                                            color:
                                                Theme.of(context).brightness ==
                                                        Brightness.dark
                                                    ? const Color(0xFF1C2923)
                                                    : Colors.white,
                                            size: 15,
                                          )
                                        : Text(
                                            days[index],
                                            style: TextStyle(
                                              color: isToday
                                                  ? streakAccent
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
                    const SizedBox(height: 1),
                    Container(
                      width: 22,
                      height: 18,
                      decoration: BoxDecoration(
                        color: context.appBackground,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.keyboard_arrow_down_rounded,
                          size: 17, color: context.appOnSurfaceMuted),
                    ),
                  ],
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
    required this.hasDialogueTask,
    required this.dialogueCompleted,
    required this.nextStep,
    required this.actionLabel,
    required this.onStart,
  });

  final int studied;
  final int goal;
  final bool hasDialogueTask;
  final bool dialogueCompleted;
  final String nextStep;
  final String actionLabel;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final progress =
        goal <= 0 ? 0.0 : (studied / goal).clamp(0.0, 1.0).toDouble();
    final goalComplete = studied >= goal;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF27664D), Color(0xFF194A38)]
              : const [Color(0xFF34845F), Color(0xFF246348)],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1D754F).withValues(alpha: isDark ? .22 : .2),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.flag_outlined,
                  color: Colors.white.withValues(alpha: .88), size: 16),
              const SizedBox(width: 7),
              Text(goalComplete ? 'HEDEF TAMAMLANDI' : 'GÜNLÜK HEDEF',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: .82),
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.1)),
              const Spacer(),
              Text('${(progress * 100).round()}%',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: .82),
                      fontSize: 12,
                      fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 12),
          _GoalMetric(
            icon: Icons.menu_book_outlined,
            label: 'KELİME',
            value: '$studied / $goal',
            progress: progress,
            color: const Color(0xFF83E5AD),
          ),
          const SizedBox(height: 9),
          _GoalMetric(
            icon: Icons.forum_outlined,
            label: 'DİYALOG',
            value: !hasDialogueTask
                ? 'Bugün yok'
                : dialogueCompleted
                    ? 'Tamamlandı'
                    : '0 / 1',
            progress: !hasDialogueTask
                ? null
                : dialogueCompleted
                    ? 1
                    : 0,
            color: const Color(0xFFFFC66D),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.arrow_forward_rounded,
                  color: Color(0xFFFFC66D), size: 15),
              const SizedBox(width: 6),
              Expanded(
                child: Text(nextStep,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: .82),
                        fontSize: 11,
                        height: 1.3,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: FilledButton(
              onPressed: onStart,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFFF9EC),
                foregroundColor:
                    isDark ? const Color(0xFF26372F) : AppTheme.primaryDark,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15)),
                textStyle:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              child: Text(actionLabel,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalMetric extends StatelessWidget {
  const _GoalMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.progress,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final double? progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 7),
        SizedBox(
          width: 62,
          child: Text(label,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: .8),
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .55)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: progress == null
                ? Container(
                    height: 6, color: Colors.white.withValues(alpha: .16))
                : LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: Colors.white.withValues(alpha: .16),
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 74,
          child: Text(value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}

class _TodayContent extends StatelessWidget {
  const _TodayContent({required this.featured});

  final DailyFeaturedContent? featured;

  @override
  Widget build(BuildContext context) {
    final content = featured;
    final cards = <Widget>[
      _ContentCard.notice(
        label: 'KELİMELER',
        title: 'Bugünün kelimelerini gör',
        subtitle: '',
        icon: Icons.translate_rounded,
        onTap: () => context.go('/words?group=daily'),
      ),
      _ContentCard.notice(
        label: 'DİYALOG',
        title: 'Bugünün diyaloğunu aç',
        subtitle: '',
        icon: Icons.forum_outlined,
        onTap: () {
          final dialogue = content?.dialogue;
          if (dialogue != null) {
            context.push('/dialogues/${Uri.encodeComponent(dialogue.id)}');
          } else {
            context.go('/words?group=new&type=dialogue');
          }
        },
      ),
    ];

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
