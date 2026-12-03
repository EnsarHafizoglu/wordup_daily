// lib/features/learning/learning_lobby.dart
part of 'learning_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Lobby (Mod Seçim) Ekranı
// ─────────────────────────────────────────────────────────────────────────────

final _categorySessionPlanProvider = FutureProvider.autoDispose
    .family<StudySessionPlan, ({String level, LearningContentType type})>(
        (ref, args) async {
  final level = args.level;
  final contentType = args.type;
  final repo = ref.watch(vocabularyRepositoryProvider);
  final prefs = await SharedPreferences.getInstance();
  final goal = ref.watch(userProfileProvider).valueOrNull?.dailyGoal ??
      prefs.getInt('daily_goal') ??
      10;
  final wordsStudiedToday =
      await ref.watch(todayStudiedWordCountProvider.future);
  final remaining = goal - wordsStudiedToday;
  final requestedCount = remaining > 0 ? remaining : 10;
  final candidates = await Future.wait([
    repo.getWords(
      level: level,
      contentType: contentType,
      dueOnly: true,
    ),
    repo.getWords(
      level: level,
      contentType: contentType,
      unseenOnly: true,
    ),
  ]);
  final dueWords = candidates[0];
  final unseenWords = candidates[1];
  final fallbackWords = await repo.getWords(
    level: level,
    contentType: contentType,
  );
  return StudySessionPlan.newWords(
    dueWords: dueWords,
    unseenWords: unseenWords,
    fallbackWords: fallbackWords,
    requestedCount: requestedCount,
  );
});

class _CategoryLearningLobby extends ConsumerWidget {
  const _CategoryLearningLobby({
    required this.level,
    required this.contentType,
    required this.onBack,
    required this.onStart,
  });

  final String level;
  final LearningContentType contentType;
  final VoidCallback onBack;
  final ValueChanged<StudySessionPlan> onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planAsync = ref.watch(_categorySessionPlanProvider(
      (level: level, type: contentType),
    ));
    final plan = planAsync.valueOrNull;
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final goal = (profile?.dailyGoal ?? 10).clamp(1, 30);
    final studied = ref.watch(todayStudiedWordCountProvider).valueOrNull ?? 0;
    final progress = (studied / goal).clamp(0.0, 1.0).toDouble();
    final accent = contentType == LearningContentType.vocabulary
        ? AppTheme.teal
        : AppTheme.accent;

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton.filledTonal(
                        onPressed: onBack,
                        icon: const Icon(Icons.arrow_back_rounded),
                        tooltip: 'Öğren sayfasına dön',
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'ÖĞRENME PLANI',
                        style: TextStyle(
                          color: context.appOnSurfaceMuted,
                          fontSize: 10,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => context.go('/level-selection/edit'),
                        icon: const Icon(Icons.tune_rounded, size: 16),
                        label: Text(level),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    contentType.label,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          letterSpacing: -.5,
                        ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Kartlara geçmeden önce bugünkü seansını gözden geçir.',
                    style: TextStyle(
                      color: context.appOnSurfaceVariant,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: AppTheme.heroGradientLight,
                      ),
                      borderRadius: BorderRadius.circular(25),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primaryDark.withValues(alpha: .18),
                          blurRadius: 22,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'BUGÜNÜN SEANSI',
                                style: TextStyle(
                                  color: AppTheme.heroHighlight,
                                  fontSize: 10,
                                  letterSpacing: 1.1,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 9),
                              Text(
                                planAsync.isLoading
                                    ? 'Seans hazırlanıyor'
                                    : planAsync.hasError
                                        ? 'Seans yüklenemedi'
                                        : '${plan?.wordCount ?? 0} kelime hazır',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 23,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Seviye $level · ${contentType.shortLabel} çalışması',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: .76),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        _GoalMapBadge(
                          progress: progress,
                          studied: studied,
                          goal: goal,
                          accent: accent,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(17),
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
                            Icon(Icons.route_rounded, color: accent, size: 18),
                            const SizedBox(width: 7),
                            Text(
                              'GÖREV ROTASI',
                              style: TextStyle(
                                color: context.appOnSurfaceMuted,
                                fontSize: 10,
                                letterSpacing: 1,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${plan?.wordCount ?? 0} durak',
                              style: TextStyle(
                                color: accent,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 15),
                        Row(
                          children: [
                            Expanded(
                              child: _QuestStop(
                                icon: Icons.replay_rounded,
                                label: 'Tekrar',
                                count: plan?.dueWordCount ?? 0,
                                color: AppTheme.accent,
                              ),
                            ),
                            _QuestConnector(color: accent),
                            Expanded(
                              child: _QuestStop(
                                icon: Icons.auto_stories_rounded,
                                label: 'Yeni',
                                count: (plan?.wordCount ?? 0) -
                                    (plan?.dueWordCount ?? 0),
                                color: accent,
                              ),
                            ),
                            _QuestConnector(color: accent),
                            Expanded(
                              child: _QuestStop(
                                icon: Icons.flag_rounded,
                                label: 'Bitiş',
                                count: null,
                                color: AppTheme.coral,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: planAsync.isLoading
                          ? null
                          : planAsync.hasError
                              ? () => ref.invalidate(
                                    _categorySessionPlanProvider(
                                      (level: level, type: contentType),
                                    ),
                                  )
                              : plan == null || plan.words.isEmpty
                                  ? null
                                  : () => onStart(plan),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.accent,
                        foregroundColor: AppTheme.textPrimaryLight,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(17),
                        ),
                        textStyle: AppTheme.font(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                        elevation: 3,
                        shadowColor: AppTheme.accent.withValues(alpha: .32),
                      ),
                      icon: Icon(planAsync.hasError
                          ? Icons.refresh_rounded
                          : Icons.play_arrow_rounded),
                      label: Text(
                        planAsync.isLoading
                            ? 'Seans hazırlanıyor…'
                            : planAsync.hasError
                                ? 'Tekrar dene'
                                : plan == null || plan.words.isEmpty
                                    ? 'Şimdilik çalışılacak kelime yok'
                                    : 'Rotaya başla · ${plan.wordCount} kelime',
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Text(
                      'Her kartta cevabını hatırlamaya çalış; sonra kendini değerlendir.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.appOnSurfaceMuted,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GoalMapBadge extends StatelessWidget {
  const _GoalMapBadge({
    required this.progress,
    required this.studied,
    required this.goal,
    required this.accent,
  });

  final double progress;
  final int studied;
  final int goal;
  final Color accent;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 91,
        height: 94,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Transform.rotate(
              angle: .17,
              child: Container(
                width: 53,
                height: 70,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 10,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                child:
                    Icon(Icons.auto_stories_rounded, color: accent, size: 25),
              ),
            ),
            SizedBox(
              width: 60,
              height: 60,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 5,
                    backgroundColor: AppTheme.primaryDark,
                    valueColor: const AlwaysStoppedAnimation(
                      AppTheme.heroHighlight,
                    ),
                  ),
                  Text(
                    '$studied/$goal',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const Positioned(
              right: 1,
              top: 1,
              child: Icon(Icons.auto_awesome_rounded,
                  color: AppTheme.heroHighlight, size: 19),
            ),
          ],
        ),
      );
}

class _QuestStop extends StatelessWidget {
  const _QuestStop({
    required this.icon,
    required this.label,
    required this.count,
    required this.color,
  });

  final IconData icon;
  final String label;
  final int? count;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .13),
              shape: BoxShape.circle,
              border:
                  Border.all(color: color.withValues(alpha: .4), width: 1.5),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              color: context.appOnSurfaceVariant,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (count != null)
            Text(
              '$count kelime',
              style: TextStyle(
                color: context.appOnSurfaceMuted,
                fontSize: 9,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      );
}

class _QuestConnector extends StatelessWidget {
  const _QuestConnector({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: SizedBox(
          width: 20,
          child: Row(
            children: List.generate(
              3,
              (index) => Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  color: color.withValues(alpha: .28 + index * .1),
                ),
              ),
            ),
          ),
        ),
      );
}

class _LobbyScreen extends ConsumerWidget {
  final String level;
  final void Function(
    LearningMode mode, {
    StudySessionPlan? plan,
    int? limit,
  }) onStart;

  const _LobbyScreen({required this.level, required this.onStart});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meta = _cefrMeta[level];
    final scheme = Theme.of(context).colorScheme;
    final planAsync = ref.watch(dailyVocabularySessionPlanProvider);
    final plan = planAsync.valueOrNull;
    final sessionSize = plan?.wordCount ?? 0;
    // Once today's stop is done, no new words until tomorrow: only reviews.
    final finishedForToday =
        ref.watch(learningPathProvider(level)).valueOrNull?.finishedForToday ??
            false;

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: RefreshIndicator(
              onRefresh: () async =>
                  ref.invalidate(learningPathProvider(level)),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('Öğren',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.w900)),
                        ),
                        Material(
                          color: context.appSurface,
                          borderRadius: BorderRadius.circular(22),
                          child: InkWell(
                            onTap: () => context.go('/level-selection/edit'),
                            borderRadius: BorderRadius.circular(22),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              child: Text(
                                  '$level · ${meta?.label ?? 'Başlangıç'}',
                                  style: TextStyle(
                                      color: scheme.primary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _TodayPathSection(level: level),
                    const SizedBox(height: 18),
                    _StudyCategoryTile(
                      width: double.infinity,
                      height: 82,
                      icon: Icons.replay_rounded,
                      title: 'Tekrar',
                      subtitle: 'Öğrendiğin kelimeleri unutma',
                      accent: AppTheme.coral,
                      onTap: () => context.go('/learn?mode=review'),
                    ),
                    if (!finishedForToday) ...[
                      const SizedBox(height: 22),
                      Text('EK ÇALIŞMA',
                          style: TextStyle(
                              color: context.appOnSurfaceMuted,
                              fontSize: 11,
                              letterSpacing: 1.1,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                        'Öğrenme yolunun dışında, seviyendeki kelimelerle serbest çalış.',
                        style: TextStyle(
                            color: context.appOnSurfaceVariant,
                            fontSize: 12,
                            height: 1.35),
                      ),
                      const SizedBox(height: 8),
                      _StudyCategoryTile(
                        width: double.infinity,
                        height: 70,
                        icon: Icons.translate_rounded,
                        title: 'Serbest kelime çalışması',
                        subtitle: planAsync.isLoading
                            ? 'Kelimeler hazırlanıyor…'
                            : sessionSize == 0
                                ? 'Bu seviyede yeni kelime kalmadı'
                                : '$sessionSize kelimelik kısa seans',
                        accent: context.appOnSurfaceMuted,
                        onTap: planAsync.isLoading || sessionSize == 0
                            ? null
                            : () => onStart(LearningMode.newWords, plan: plan),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The learner's current stop on the learning path, shown as today's work.
class _TodayPathSection extends ConsumerWidget {
  const _TodayPathSection({required this.level});

  final String level;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pathAsync = ref.watch(learningPathProvider(level));
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final dailyGoal = (profile?.dailyGoal ?? 10).clamp(1, 30);
    final studied = ref.watch(todayStudiedWordCountProvider).valueOrNull ?? 0;
    final goalProgress = (studied / dailyGoal).clamp(0.0, 1.0).toDouble();

    Widget label(String text) => Text(text,
        style: TextStyle(
            color: context.appOnSurfaceMuted,
            fontSize: 11,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w800));

    final goalRow = Row(children: [
      Icon(Icons.local_fire_department_rounded,
          size: 18,
          color: studied >= dailyGoal
              ? AppTheme.accent
              : context.appOnSurfaceMuted),
      const SizedBox(width: 6),
      Text(
        studied >= dailyGoal
            ? 'Günlük hedef tamam · $studied kelime'
            : 'Bugün $studied / $dailyGoal kelime',
        style: TextStyle(
            color: context.appOnSurfaceVariant,
            fontSize: 12,
            fontWeight: FontWeight.w700),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: goalProgress,
            minHeight: 5,
            backgroundColor: context.appOutline,
            valueColor: const AlwaysStoppedAnimation(AppTheme.accent),
          ),
        ),
      ),
    ]);

    final body = pathAsync.when<Widget>(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => _PathNotice(
        icon: Icons.cloud_off_rounded,
        text: 'Öğrenme yolu yüklenemedi. İnternet bağlantını kontrol et.',
        action: 'Yeniden dene',
        onPressed: () => ref.invalidate(learningPathProvider(level)),
      ),
      data: (snapshot) {
        if (snapshot.requiresSignIn) {
          return const _PathNotice(
            icon: Icons.lock_outline_rounded,
            text: 'Öğrenme yolun için giriş yap. Duraklar hesabındaki '
                'ilerlemeye göre açılır.',
          );
        }
        if (snapshot.isEmpty) {
          return const _PathNotice(
            icon: Icons.route_outlined,
            text: 'Bu seviyenin öğrenme yolu henüz hazır değil.',
          );
        }
        final steps = snapshot.steps;
        final current = snapshot.currentStep;
        final currentIndex =
            current == null ? steps.length : steps.indexOf(current);
        final upcoming = steps.skip(currentIndex + 1).take(3).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (current == null)
              const LearningPathDoneCard()
            else if (current.waitsForTomorrow)
              LearningPathTodayDoneCard(next: current)
            else
              LearningPathCurrentCard(step: current),
            if (upcoming.isNotEmpty) ...[
              const SizedBox(height: 18),
              label('SIRADAKİ DURAKLAR'),
              const SizedBox(height: 6),
              for (var i = 0; i < upcoming.length; i++)
                LearningPathStopRow(
                  step: upcoming[i],
                  number: upcoming[i].sequenceNo,
                  isCurrent: false,
                  isFirst: i == 0,
                  isLast: i == upcoming.length - 1,
                ),
            ],
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => context.push('/dialogues'),
                icon: const Icon(Icons.route_rounded, size: 18),
                label: Text(
                    'Tüm öğrenme yolunu gör · ${snapshot.completedCount}/${steps.length}'),
              ),
            ),
          ],
        );
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        label('BUGÜNKÜ ÇALIŞMAN'),
        const SizedBox(height: 8),
        goalRow,
        const SizedBox(height: 12),
        body,
      ],
    );
  }
}

class _PathNotice extends StatelessWidget {
  const _PathNotice({
    required this.icon,
    required this.text,
    this.action,
    this.onPressed,
  });

  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: context.appSurface,
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          border: Border.all(color: context.appOutline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, color: context.appOnSurfaceMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Text(text,
                    style: TextStyle(
                        color: context.appOnSurfaceVariant,
                        fontSize: 14,
                        height: 1.4)),
              ),
            ]),
            if (action != null) ...[
              const SizedBox(height: 10),
              FilledButton(onPressed: onPressed, child: Text(action!)),
            ],
          ],
        ),
      );
}

class _StudyCategoryTile extends StatelessWidget {
  const _StudyCategoryTile({
    required this.width,
    required this.height,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.accent,
  });

  final double width;
  final double height;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(19),
      side: BorderSide(color: accent.withValues(alpha: .27)),
    );
    return SizedBox(
      width: width,
      height: height,
      child: Material(
        color: Colors.transparent,
        shape: shape,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: Ink(
            decoration: BoxDecoration(
              color: Color.lerp(
                  context.appSurface, accent, context.isDarkMode ? .24 : .09),
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: accent.withValues(alpha: .27)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(width: 4, color: accent),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(13, 9, 12, 9),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: .14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: accent.withValues(alpha: .25)),
                          ),
                          alignment: Alignment.center,
                          child: Icon(icon, size: 21, color: accent),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.appOnSurface,
                                  fontSize: 15,
                                  height: 1.1,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -.2,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.appOnSurfaceVariant,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 31,
                          height: 31,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: .12),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.arrow_outward_rounded,
                            size: 16,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
