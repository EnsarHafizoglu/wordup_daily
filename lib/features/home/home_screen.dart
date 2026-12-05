import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/premium.dart';
import '../../data/repositories/daily_review_repository.dart';
import '../learning/unit_word_chips.dart';
import '../social/home_buddy_card.dart';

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
    // Load the stop's word chips now, so the Learn tab shows them at once.
    if (pathStep != null && pathStep.wordIds.isNotEmpty) {
      ref.watch(wordsByIdsProvider(pathStep.wordIds.join(',')));
    }
    final dialoguesToday =
        ref.watch(todayDialogueCountProvider).valueOrNull ?? 0;
    // Today's task is one stop: learn its words, then play its dialogue.
    final todayDone = finishedForToday ||
        (pathAsync.hasValue && pathStep == null) ||
        dialoguesToday > 0;
    // Same list the review session studies, so the number always matches.
    final reviewAsync = ref.watch(reviewWordsProvider);
    final dueCount = reviewAsync.valueOrNull?.length ?? 0;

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
    final step = pathStep;
    final dialogueTitle = step == null
        ? 'Diyalog yolculuğu'
        : step.dialogueUnlocked
            ? step.displayTitle
            : '${step.displayTitle} · kilitli';
    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            // Ana sayfa tek bakışta: her şey bir ekrana sığar. Çok küçük
            // ekranlarda taşmasın diye yalnızca o zaman kaydırılır.
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                                        text: 'Word',
                                        style: AppTheme.display(
                                            fontSize: 19,
                                            fontWeight: FontWeight.w700,
                                            color: context.appOnSurface)),
                                    TextSpan(
                                        text: 'rive',
                                        style: AppTheme.display(
                                            fontSize: 19,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.brandAccent(context.isDarkMode))),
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
                                        color: _accent(context),
                                        fontSize: 11,
                                        letterSpacing: .6,
                                        fontWeight: FontWeight.w800)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Spacer(),
                          Text(
                            name.isEmpty ? greeting : '$greeting, $name',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(fontSize: 20, height: 1.15),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            todayDone
                                ? 'Bugünlük bitti, yarın yeni durak açılacak.'
                                : step == null
                                    ? 'Bugünün durağı hazırlanıyor.'
                                    : 'Bugünün durağı: ${step.displayTitle}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: context.appOnSurfaceVariant,
                                fontSize: 13.5),
                          ),
                          const SizedBox(height: 10),
                          const Spacer(),
                          _GoalHero(
                            wordsLearned: todayDone || step == null
                                ? null
                                : step.learnedWordIds.length,
                            wordsTotal: step?.wordIds.length ?? 0,
                            todayDone: todayDone,
                            nextStep: nextStep,
                            actionLabel: actionLabel,
                            onStart: onStart,
                          ),
                          const SizedBox(height: 10),
                          const Spacer(),
                          _WeeklyStreakStrip(
                            streakCount: streak?.count ?? 0,
                            completedDays: streak?.studyDateKeys ?? const {},
                            freezeDays: ref
                                    .watch(socialProvider)
                                    .valueOrNull
                                    ?.freezeDays ??
                                const {},
                            footer: const HomeBuddyCard(embedded: true),
                            onOpenHistory: () => context.push('/history'),
                            onSelectDate: (date) => context.push(
                              '/history?date=${DailyReviewRepository.dateKey(date)}',
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Spacer(),
                          Row(children: [
                            Expanded(
                              child: _HomeTile(
                                tone: _TileTone.words,
                                icon: Icons.translate_rounded,
                                label: 'KELİMELER',
                                title: 'Bugünün kelimeleri',
                                onTap: () => context.go('/words?group=daily'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _HomeTile(
                                tone: _TileTone.dialogue,
                                icon: step != null && !step.dialogueUnlocked
                                    ? Icons.lock_outline_rounded
                                    : Icons.forum_outlined,
                                label: 'DİYALOG',
                                title: dialogueTitle,
                                onTap: () {
                                  if (step != null && step.dialogueUnlocked) {
                                    context.push(
                                        '/dialogues/${Uri.encodeComponent(step.dialogueId)}');
                                  } else {
                                    context.go('/dialogues');
                                  }
                                },
                              ),
                            ),
                          ]),
                          const SizedBox(height: 10),
                          Row(children: [
                            Expanded(
                              child: _HomeTile(
                                count: !reviewAsync.hasValue
                                    ? '—'
                                    : '$dueCount',
                                label: 'TEKRAR',
                                title: 'kelime bekliyor',
                                onTap: () => context.go('/learn?mode=review'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _HomeTile(
                                icon: Icons.extension_rounded,
                                label: 'OYUN',
                                title: 'Hafıza oyunu',
                                onTap: () => context.go('/evening-test'),
                              ),
                            ),
                          ]),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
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
    this.freezeDays = const {},
    this.footer,
    required this.onOpenHistory,
    required this.onSelectDate,
  });

  final int streakCount;
  final Set<String> completedDays;

  /// Days saved by a streak freeze.
  final Set<String> freezeDays;

  /// Kartın altında, ince bir çizgiyle ayrılan satır (seri arkadaşı).
  final Widget? footer;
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
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: onOpenHistory,
              borderRadius: footer == null
                  ? BorderRadius.circular(AppTheme.radiusLg)
                  : const BorderRadius.vertical(
                      top: Radius.circular(AppTheme.radiusLg)),
              child: Padding(
                padding:
                    EdgeInsets.fromLTRB(12, 12, 12, footer == null ? 12 : 6),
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
                                final frozen =
                                    !done && freezeDays.contains(key);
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
                                              color: isToday || done || frozen
                                                  ? streakAccent
                                                  : context.appOutline,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: frozen
                                              ? const Icon(
                                                  Icons.ac_unit_rounded,
                                                  color: streakAccent,
                                                  size: 13)
                                              : done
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
                                                        fontWeight:
                                                            FontWeight.w700,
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
            if (footer != null) ...[
              Divider(
                height: 1,
                thickness: 1,
                indent: 12,
                endIndent: 12,
                color: context.appOutline,
              ),
              footer!,
            ],
          ],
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
    final accent = AppTheme.brandAccent(context.isDarkMode);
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
                      color: accent.withValues(alpha: isDark ? .08 : .07)),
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
                      color: accent.withValues(alpha: isDark ? .06 : .05)),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GoldEyebrow(
                        todayDone ? 'BUGÜNLÜK BİTTİ' : 'BUGÜNÜN DURAĞI',
                        color: accent),
                    const Spacer(),
                    Text('${(progress * 100).round()}%',
                        style: AppTheme.display(
                            color: accent,
                            fontSize: 22,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 12),
                _GoalMetric(
                  icon: Icons.menu_book_outlined,
                  label: 'KELİME',
                  value: todayDone
                      ? 'Tamam'
                      : learned == null
                          ? '-'
                          : '$learned / $wordsTotal',
                  progress: wordProgress,
                  color: AppTheme.progress(isDark),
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
                  color: AppTheme.dialogue(isDark),
                ),
                const SizedBox(height: 13),
                Container(
                    height: 1, color: context.appOutline),
                const SizedBox(height: 11),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.auto_awesome_rounded, color: accent, size: 15),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(nextStep,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: soft,
                              fontSize: 12.5,
                              height: 1.4,
                              fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                GoldButton(
                  brand: true,
                  height: 50,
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
        Icon(icon, color: AppTheme.brandAccent(context.isDarkMode), size: 16),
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

/// Ana sayfa kutucuklarının renk tonu: kelimeler yeşil, diyalog lacivert.
enum _TileTone { neutral, words, dialogue }

class _HomeTile extends StatelessWidget {
  const _HomeTile({
    required this.label,
    required this.title,
    required this.onTap,
    this.icon,
    this.count,
    this.tone = _TileTone.neutral,
  });

  final String label;
  final String title;
  final IconData? icon;
  final String? count;
  final VoidCallback onTap;
  final _TileTone tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = context.isDarkMode;
    final (Color? fill, Color iconBg, Color iconFg, Color labelColor) =
        switch (tone) {
      _TileTone.words => (
          null,
          isDark ? AppTheme.mintContainer : AppTheme.brandGreenLight,
          AppTheme.brandAccent(context.isDarkMode),
          AppTheme.brandAccent(context.isDarkMode),
        ),
      _TileTone.dialogue => (
          isDark ? AppTheme.navySurface : AppTheme.navyLight,
          isDark
              ? Colors.white.withValues(alpha: .08)
              : Colors.white.withValues(alpha: .75),
          AppTheme.dialogue(isDark),
          AppTheme.dialogue(isDark),
        ),
      _TileTone.neutral => (
          null,
          scheme.surfaceContainerLow,
          context.appOnSurfaceVariant,
          context.appOnSurfaceMuted,
        ),
    };
    return AppSurfaceCard(
      radius: AppTheme.radiusMd + 2,
      onTap: onTap,
      color: fill,
      child: SizedBox(
        height: 64,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                ),
                child: count != null
                    ? Text(count!,
                        style: AppTheme.font(
                            color: iconFg,
                            fontSize: 19,
                            fontWeight: FontWeight.w800))
                    : Icon(icon, size: 20, color: iconFg),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: labelColor,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1)),
                    const SizedBox(height: 2),
                    Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.appOnSurface,
                            fontSize: 13,
                            height: 1.2,
                            fontWeight: FontWeight.w700)),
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
