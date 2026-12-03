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
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final dailyGoal = (profile?.dailyGoal ?? 10).clamp(1, 30);
    final studied = ref.watch(todayStudiedWordCountProvider).valueOrNull ?? 0;
    final goalCompleted = studied >= dailyGoal;
    final plan = planAsync.valueOrNull;
    final sessionSize = plan?.wordCount ?? 0;
    final dueCount = plan?.dueWordCount ?? 0;
    final progress = (studied / dailyGoal).clamp(0.0, 1.0).toDouble();
    final isBeginner = level == 'A1';

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: SingleChildScrollView(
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
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(19),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: AppTheme.heroGradientLight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primaryDark.withValues(alpha: .2),
                          blurRadius: 24,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    goalCompleted
                                        ? 'GÜNLÜK HEDEF TAMAMLANDI'
                                        : 'BUGÜNÜN ÖĞRENME PLANI',
                                    style: const TextStyle(
                                      color: AppTheme.heroHighlight,
                                      fontSize: 10,
                                      letterSpacing: 1.1,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 9),
                                  Text(
                                    planAsync.isLoading
                                        ? 'Planın hazırlanıyor'
                                        : planAsync.hasError
                                            ? 'Plan yüklenemedi'
                                            : goalCompleted
                                                ? 'İstersen devam et'
                                                : 'Küçük adımlar, büyük ilerleme.',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      height: 1.2,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    planAsync.hasError
                                        ? 'Tekrar deneyerek planını yenileyebilirsin.'
                                        : '$sessionSize kelimelik seans · ${dueCount > 0 ? '$dueCount tekrar' : 'yeni kelimeler'}',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: .72),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 58,
                              height: 58,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  CircularProgressIndicator(
                                    value: progress,
                                    strokeWidth: 5,
                                    backgroundColor:
                                        Colors.white.withValues(alpha: .18),
                                    valueColor: const AlwaysStoppedAnimation(
                                      AppTheme.heroHighlight,
                                    ),
                                  ),
                                  Text(
                                    '$studied/$dailyGoal',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 17),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton(
                            onPressed: planAsync.isLoading || sessionSize == 0
                                ? (planAsync.hasError
                                    ? () => ref.invalidate(
                                        dailyVocabularySessionPlanProvider)
                                    : null)
                                : () =>
                                    onStart(LearningMode.newWords, plan: plan),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppTheme.primaryDark,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15)),
                              textStyle: AppTheme.font(
                                  fontSize: 13, fontWeight: FontWeight.w900),
                            ),
                            child: Text(
                              planAsync.isLoading
                                  ? 'Kelimeler hazırlanıyor…'
                                  : planAsync.hasError
                                      ? 'Tekrar dene'
                                      : goalCompleted
                                          ? 'Ek çalışma başlat · $sessionSize kelime'
                                          : 'Çalışmaya başla · $sessionSize kelime',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        if (!planAsync.isLoading &&
                            !planAsync.hasError &&
                            sessionSize == 0) ...[
                          const SizedBox(height: 9),
                          Text(
                            'Bu seviyede yeni kelime kalmadı. Tekrar bölümünden çalışabilirsin.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: .76),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 17),
                  Text('Ne öğrenmek istersin?',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 10),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final tileWidth = constraints.maxWidth;
                      const tileHeight = 82.0;
                      return Column(
                        children: [
                          _StudyCategoryTile(
                            width: tileWidth,
                            height: tileHeight,
                            icon: Icons.translate_rounded,
                            title: 'Kelimeler',
                            subtitle: 'Günlük sözcükler',
                            accent: AppTheme.teal,
                            onTap: () => context.go('/learn?type=vocabulary'),
                          ),
                          const SizedBox(height: 8),
                          _StudyCategoryTile(
                            width: tileWidth,
                            height: tileHeight,
                            icon: Icons.lightbulb_outline_rounded,
                            title: 'Deyimler',
                            subtitle: isBeginner
                                ? 'A2’den başlar'
                                : 'Günlük deyimler',
                            locked: isBeginner,
                            accent: AppTheme.accent,
                            onTap: isBeginner
                                ? null
                                : () => context.go('/learn?type=idiom'),
                          ),
                          const SizedBox(height: 8),
                          _StudyCategoryTile(
                            width: tileWidth,
                            height: tileHeight,
                            icon: Icons.chat_bubble_outline_rounded,
                            title: 'Öğrenme yolu',
                            subtitle: 'Kelimelerden diyaloğa ilerle',
                            accent: AppTheme.levelA2,
                            onTap: () => context.push('/dialogues'),
                          ),
                          const SizedBox(height: 8),
                          _StudyCategoryTile(
                            width: tileWidth,
                            height: tileHeight,
                            icon: Icons.replay_rounded,
                            title: 'Tekrar',
                            subtitle: 'Tekrar zamanı gelenler',
                            accent: AppTheme.coral,
                            onTap: () => context.go('/learn?mode=review'),
                          ),
                        ],
                      );
                    },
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

class _StudyCategoryTile extends StatelessWidget {
  const _StudyCategoryTile({
    required this.width,
    required this.height,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.accent,
    this.locked = false,
  });

  final double width;
  final double height;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Color accent;
  final bool locked;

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
                            locked
                                ? Icons.lock_outline_rounded
                                : Icons.arrow_outward_rounded,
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
