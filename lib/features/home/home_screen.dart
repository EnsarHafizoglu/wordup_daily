import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/premium.dart';
import '../../data/models/learning_unit.dart';
import '../../data/repositories/daily_review_repository.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final streak = ref.watch(dailyStudyStreakProvider).valueOrNull;
    final userLevelCode = profile?.level ?? 'A1';
    final pathAsync = ref.watch(learningPathProvider(userLevelCode));
    final pathStep = pathAsync.valueOrNull?.currentStep;
    final finishedForToday = pathAsync.valueOrNull?.finishedForToday ?? false;
    final dialoguesToday =
        ref.watch(todayDialogueCountProvider).valueOrNull ?? 0;
    final planAsync = ref.watch(dailyVocabularySessionPlanProvider);
    final plan = planAsync.valueOrNull;
    // Today's task is one stop: learn its words, then play its dialogue.
    final todayDone = finishedForToday ||
        (pathAsync.hasValue && pathStep == null) ||
        dialoguesToday > 0;
    final dueCount = plan?.availableDueWordCount ?? 0;

    // One rule drives the plan: learn the words of the next stop, then play
    // the dialogue those words appear in. Free practice comes after the path.
    final String nextStep;
    final String actionLabel;
    final VoidCallback onStart;
    if (pathAsync.isLoading && !pathAsync.hasValue) {
      nextStep = 'Günlük planın hazırlanıyor.';
      actionLabel = 'Plan hazırlanıyor…';
      onStart = () {};
    } else if (pathStep != null && pathStep.canStudyWords) {
      final left = pathStep.unlearnedWordIds.length;
      nextStep = '$left kelime öğren, ardından bu kelimelerin geçtiği '
          '“${pathStep.displayTitle}” diyaloğu açılır.';
      actionLabel = 'Kelimeleri öğren · $left';
      onStart =
          () => context.go('/learn?unitId=${Uri.encodeComponent(pathStep.id)}');
    } else if (pathStep != null && pathStep.dialogueUnlocked) {
      nextStep = 'Kelimeler hazır. Şimdi onları “${pathStep.displayTitle}” '
          'diyaloğunda kullan.';
      actionLabel = 'Diyaloğu oyna';
      onStart = () => context
          .push('/dialogues/${Uri.encodeComponent(pathStep.dialogueId)}');
    } else if (finishedForToday) {
      // One new stop a day: after it, only reviews until tomorrow.
      nextStep = dueCount > 0
          ? 'Bugünün durağını bitirdin. Yarın yeni durak açılacak. '
              'İstersen $dueCount kelimeyi tekrar et.'
          : 'Bugünlük bitti! Yarın yeni durak açılacak.';
      actionLabel =
          dueCount > 0 ? 'Tekrarları çalış · $dueCount' : 'Öğrenme yolunu gör';
      onStart = dueCount > 0
          ? () => context.go('/learn?mode=review')
          : () => context.go('/learn');
    } else if (dueCount > 0) {
      nextStep = '$dueCount kelimenin tekrarı geldi.';
      actionLabel = 'Tekrarları çalış · $dueCount';
      onStart = () => context.go('/learn?mode=review');
    } else {
      nextStep = 'Günlük planın tamamlandı. İstersen ek çalışma yap.';
      actionLabel = 'Ek çalışma yap';
      onStart = () => context.go('/learn');
    }
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Günaydın'
        : hour < 18
            ? 'İyi günler'
            : 'İyi akşamlar';
    final name = profile?.firstName.trim() ?? '';
    final userLevel = userLevelCode;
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
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: AppTheme.goldGradient,
                                ),
                                borderRadius: BorderRadius.circular(11),
                                boxShadow: AppTheme.goldShadow,
                              ),
                              alignment: Alignment.center,
                              child: Text('W',
                                  style: AppTheme.display(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      height: 1,
                                      color: AppTheme.onGold)),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Text.rich(
                                TextSpan(children: [
                                  TextSpan(
                                      text: 'WordUp ',
                                      style: AppTheme.display(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w700,
                                          color: context.appOnSurface)),
                                  TextSpan(
                                      text: 'Daily',
                                      style: AppTheme.display(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w500,
                                          color: context.heroAccent)),
                                ]),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: context.appSurface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color: AppTheme.accent
                                        .withValues(alpha: .55)),
                              ),
                              child: Text(userLevel,
                                  style: TextStyle(
                                      color: context.heroAccent,
                                      fontSize: 11,
                                      letterSpacing: .6,
                                      fontWeight: FontWeight.w800)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                name.isEmpty
                                    ? '$greeting 👋'
                                    : '$greeting, $name',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                            todayDone
                                ? 'Bugünlük bitti, yarın yeni durak açılacak.'
                                : pathStep == null
                                    ? 'Bugünün durağı hazırlanıyor.'
                                    : 'Bugünün durağı: ${pathStep.displayTitle}',
                            style: TextStyle(
                                color: context.appOnSurfaceVariant,
                                fontSize: 13.5,
                                height: 1.35)),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
                  sliver: SliverToBoxAdapter(
                    child: _GoalHero(
                      wordsLearned: todayDone || pathStep == null
                          ? null
                          : pathStep.learnedWordIds.length,
                      wordsTotal: pathStep?.wordIds.length ?? 0,
                      todayDone: todayDone,
                      nextStep: nextStep,
                      actionLabel: actionLabel,
                      onStart: onStart,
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
                    child: _TodayContent(step: pathStep),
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

Color _accent(BuildContext context) => context.isDarkMode
    ? Theme.of(context).colorScheme.secondary
    : AppTheme.accentDark;

const Color _streakAccent = AppTheme.accent;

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
    const days = ['Pt', 'Sa', 'Ça', 'Pe', 'Cu', 'Ct', 'Pz'];
    final accent = _accent(context);
    const streakAccent = _streakAccent;
    final todayCompleted = completedDays.contains(
      DailyReviewRepository.dateKey(today),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: context.appCardShadow,
      ),
      child: Material(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        child: InkWell(
          onTap: onOpenHistory,
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: AppTheme.streakGradient,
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
                                              color: Theme.of(context)
                                                          .brightness ==
                                                      Brightness.dark
                                                  ? AppTheme.bgDark
                                                  : Colors.white,
                                              size: 15,
                                            )
                                          : Text(
                                              days[index],
                                              style: TextStyle(
                                                color: isToday
                                                    ? streakAccent
                                                    : context
                                                        .appOnSurfaceVariant,
                                                fontSize: 8,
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
      ),
    );
  }
}

class _GoalHero extends StatelessWidget {
  const _GoalHero({
    required this.wordsLearned,
    required this.wordsTotal,
    required this.todayDone,
    required this.nextStep,
    required this.actionLabel,
    required this.onStart,
  });

  /// Words of today's stop already learned; null once the stop is done.
  final int? wordsLearned;
  final int wordsTotal;
  final bool todayDone;
  final String nextStep;
  final String actionLabel;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final learned = wordsLearned;
    final wordProgress = todayDone
        ? 1.0
        : learned == null || wordsTotal == 0
            ? 0.0
            : (learned / wordsTotal).clamp(0.0, 1.0).toDouble();
    final dialogueReady = !todayDone && wordProgress >= 1;
    final progress = todayDone ? 1.0 : wordProgress * .5;
    final soft = context.heroFgSoft;
    final accent = context.heroAccent;
    return Container(
      decoration: context.heroDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // İnce altın halkalar: kartın köşesinde sessiz bir süs.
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
          Positioned(
            right: -14,
            top: -24,
            child: IgnorePointer(
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: AppTheme.accent
                          .withValues(alpha: isDark ? .10 : .16)),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GoldEyebrow(
                        todayDone ? 'BUGÜNLÜK BİTTİ' : 'BUGÜNÜN DURAĞI'),
                    const Spacer(),
                    Text('${(progress * 100).round()}%',
                        style: AppTheme.display(
                            color: accent,
                            fontSize: 22,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 14),
                _GoalMetric(
                  icon: Icons.menu_book_outlined,
                  label: 'KELİME',
                  value: todayDone
                      ? 'Tamam'
                      : learned == null
                          ? '-'
                          : '$learned / $wordsTotal',
                  progress: wordProgress,
                  color: AppTheme.heroSuccess,
                ),
                const SizedBox(height: 11),
                _GoalMetric(
                  icon: Icons.forum_outlined,
                  label: 'DİYALOG',
                  value: todayDone
                      ? 'Bitti'
                      : dialogueReady
                          ? 'Hazır'
                          : 'Kilitli',
                  progress: todayDone ? 1 : 0,
                  color: AppTheme.heroHighlight,
                ),
                const SizedBox(height: 16),
                Container(height: 1, color: AppTheme.accent.withValues(alpha: .22)),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.auto_awesome_rounded, color: accent, size: 15),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(nextStep,
                          style: TextStyle(
                              color: soft,
                              fontSize: 12.5,
                              height: 1.4,
                              fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                GoldButton(
                  label: actionLabel,
                  onPressed: onStart,
                  icon: Icons.arrow_forward_rounded,
                ),
              ],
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
        Icon(icon, color: context.heroAccent, size: 16),
        const SizedBox(width: 7),
        SizedBox(
          width: 62,
          child: Text(label,
              style: TextStyle(
                  color: context.heroFgSoft,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: progress == null
                ? Container(height: 5, color: context.heroTrack)
                : LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    backgroundColor: context.heroTrack,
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
              style: TextStyle(
                  color: context.heroFg,
                  fontSize: 13,
                  fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}

class _TodayContent extends StatelessWidget {
  const _TodayContent({required this.step});

  /// The learning-path stop to work on, if any.
  final LearningUnitStep? step;

  @override
  Widget build(BuildContext context) {
    final step = this.step;
    final cards = <Widget>[
      _ContentCard.notice(
        label: 'KELİMELER',
        title: 'Bugün çalıştığın kelimeler',
        subtitle: '',
        icon: Icons.translate_rounded,
        onTap: () => context.go('/words?group=daily'),
      ),
      _ContentCard.notice(
        label: 'DİYALOG',
        title: step == null
            ? 'Diyalog yolculuğuna göz at'
            : step.dialogueUnlocked
                ? 'Sıradaki: ${step.displayTitle}'
                : '${step.displayTitle} · kilitli',
        subtitle: step == null || step.dialogueUnlocked
            ? ''
            : '${step.unlearnedWordIds.length} kelime öğrenince açılır',
        icon: step != null && !step.dialogueUnlocked
            ? Icons.lock_outline_rounded
            : Icons.forum_outlined,
        onTap: () {
          if (step != null && step.dialogueUnlocked) {
            context.push('/dialogues/${Uri.encodeComponent(step.dialogueId)}');
          } else {
            context.go('/dialogues');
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
              SizedBox(height: 64, child: cards[index]),
              if (index != cards.length - 1) const SizedBox(height: 10),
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
    final scheme = Theme.of(context).colorScheme;
    return AppSurfaceCard(
      radius: AppTheme.radiusMd + 2,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              ),
              child: Icon(icon,
                  size: 20,
                  color: context.isDarkMode
                      ? scheme.primary
                      : AppTheme.accentDark),
            ),
            const SizedBox(width: 12),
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
                                color: context.appOnSurfaceMuted,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: .8)),
                      ),
                      if (subtitle.isNotEmpty)
                        Flexible(
                          child: Text(subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: context.heroAccent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700)),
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
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                color: context.appOnSurfaceMuted, size: 22),
          ],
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
                    label: 'Hafıza oyunu oyna',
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
    return AppSurfaceCard(
      radius: AppTheme.radiusMd + 2,
      onTap: onTap,
      child: SizedBox(
        height: 68,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              if (icon == null) ...[
                Text(count!,
                    style: TextStyle(
                        color: _accent(context),
                        fontSize: 24,
                        fontWeight: FontWeight.w800)),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(label,
                        style: TextStyle(
                            color: context.appOnSurface,
                            fontSize: 12,
                            height: 1.2,
                            fontWeight: FontWeight.w700))),
              ] else ...[
                Icon(icon, color: _accent(context), size: 22),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.appOnSurface,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700))),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
