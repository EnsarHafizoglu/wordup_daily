import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/premium.dart';
import '../../data/models/dialogue.dart';
import '../../data/models/learning_content_type.dart';
import '../../data/repositories/daily_review_repository.dart';
import '../../database/database_helper.dart';

class StudyCalendarOverview {
  const StudyCalendarOverview({
    required this.wordDates,
    required this.dialogueDates,
  });

  final Map<String, int> wordDates;
  final Map<String, int> dialogueDates;

  Set<String> get activeDateKeys => {...wordDates.keys, ...dialogueDates.keys};

  int countForMonth(String monthPrefix) =>
      activeDateKeys.where((key) => key.startsWith(monthPrefix)).length;

  int completedStopsForMonth(String monthPrefix) =>
      dialogueDates.keys.where((key) => key.startsWith(monthPrefix)).length;
}

final studyHistoryOverviewProvider =
    FutureProvider.autoDispose<StudyCalendarOverview>((ref) async {
  final wordDates =
      await DailyReviewRepository(DatabaseHelper()).getStudyDateCounts();
  final dialogueDates = await ref
      .watch(dialogueRepositoryProvider)
      .getCompletedDialogueDateCounts();
  return StudyCalendarOverview(
    wordDates: wordDates,
    dialogueDates: dialogueDates,
  );
});

class StudyHistoryDayData {
  const StudyHistoryDayData({
    required this.words,
    required this.dialogues,
    this.memoryGame,
  });

  final List<DailyStudyHistoryItem> words;
  final List<Dialogue> dialogues;
  final MemoryGameCompletionSummary? memoryGame;
}

final studyHistoryDayProvider = FutureProvider.autoDispose
    .family<StudyHistoryDayData, String>((ref, dateKey) async {
  final date = DateTime.tryParse(dateKey) ?? DateTime.now();
  final dailyReview = DailyReviewRepository(DatabaseHelper());
  final dialogueRepository = ref.watch(dialogueRepositoryProvider);
  final words = await dailyReview.getStudyHistoryForDate(date);
  final dialogues = await dialogueRepository.getCompletedDialoguesForDate(date);
  final memoryGame = await dailyReview.getMemoryGameCompletionForDate(date);
  return StudyHistoryDayData(
    words: words,
    dialogues: dialogues,
    memoryGame: memoryGame,
  );
});

class StudyHistoryScreen extends ConsumerStatefulWidget {
  const StudyHistoryScreen({super.key, this.initialDate});

  final DateTime? initialDate;

  @override
  ConsumerState<StudyHistoryScreen> createState() => _StudyHistoryScreenState();
}

class _StudyHistoryScreenState extends ConsumerState<StudyHistoryScreen> {
  late DateTime _selectedDate;
  late DateTime _visibleMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final initial = widget.initialDate ?? now;
    _selectedDate = DateTime(initial.year, initial.month, initial.day);
    _visibleMonth = DateTime(initial.year, initial.month);
  }

  void _openDate(DateTime date) => context.push(
        '/history/day?date=${DailyReviewRepository.dateKey(date)}',
      );

  void _selectOrOpenDate(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    if (_sameDate(normalized, _selectedDate)) {
      _openDate(normalized);
      return;
    }
    setState(() => _selectedDate = normalized);
  }

  void _changeMonth(int amount) {
    final today = DateTime.now();
    final nextMonth = DateTime(_visibleMonth.year, _visibleMonth.month + amount);
    final isCurrentMonth =
        nextMonth.year == today.year && nextMonth.month == today.month;
    setState(() {
      _visibleMonth = nextMonth;
      _selectedDate = isCurrentMonth
          ? DateTime(today.year, today.month, today.day)
          : DateTime(nextMonth.year, nextMonth.month, 1);
    });
  }

  void _jumpToToday() {
    final today = DateTime.now();
    setState(() {
      _visibleMonth = DateTime(today.year, today.month);
      _selectedDate = DateTime(today.year, today.month, today.day);
    });
  }

  @override
  Widget build(BuildContext context) {
    final overviewAsync = ref.watch(studyHistoryOverviewProvider);
    final streakSummary = ref.watch(dailyStudyStreakProvider).valueOrNull;
    final social = ref.watch(socialProvider).valueOrNull;
    final streak = streakSummary?.count ?? 0;
    final goalCompletedToday = streakSummary?.goalCompletedToday ?? false;
    final freezeDays = social?.freezeDays ?? const <String>{};
    final freezeCount = social?.streakFreezes;
    final today = DateTime.now();
    final isCurrentMonth = _visibleMonth.year == today.year &&
        _visibleMonth.month == today.month;
    final monthName = _monthNames[_visibleMonth.month - 1];
    final monthPrefix =
        '${_visibleMonth.year.toString().padLeft(4, '0')}-${_visibleMonth.month.toString().padLeft(2, '0')}-';
    final selectedKey = DailyReviewRepository.dateKey(_selectedDate);
    final selectedDayAsync = ref.watch(studyHistoryDayProvider(selectedKey));

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 18, 6),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Geri',
                        onPressed: () => context.pop(),
                        style: IconButton.styleFrom(
                          backgroundColor: context.appSurface,
                          foregroundColor: context.appOnSurface,
                          side: BorderSide(color: context.appOutline),
                        ),
                        icon: const Icon(Icons.arrow_back_rounded, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const GoldEyebrow('SERİ VE TAKVİM'),
                            const SizedBox(height: 2),
                            Text(
                              'Çalışma geçmişim',
                              style: AppTheme.display(
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                                color: context.appOnSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!isCurrentMonth || !_sameDate(_selectedDate, today))
                        TextButton(
                          onPressed: _jumpToToday,
                          style: TextButton.styleFrom(
                            foregroundColor: context.heroAccent,
                            backgroundColor: context.appSurface,
                            side: BorderSide(
                              color: AppTheme.accent.withValues(alpha: .45),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                          ),
                          child: Text(
                            'Bugün',
                            style: AppTheme.font(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: context.heroAccent,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _StreakHeroCard(
                          streak: streak,
                          goalCompletedToday: goalCompletedToday,
                          monthActiveDays: overviewAsync.valueOrNull
                              ?.countForMonth(monthPrefix),
                          monthCompletedStops: overviewAsync.valueOrNull
                              ?.completedStopsForMonth(monthPrefix),
                          totalActiveDays: overviewAsync
                              .valueOrNull?.activeDateKeys.length,
                          freezeCount: freezeCount,
                          onTapFriends: social == null
                              ? null
                              : () => context.push('/friends'),
                        ),
                        const SizedBox(height: 16),
                        AppSurfaceCard(
                          radius: 24,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    _MonthArrowButton(
                                      tooltip: 'Önceki ay',
                                      icon: Icons.chevron_left_rounded,
                                      onPressed: () => _changeMonth(-1),
                                    ),
                                    Expanded(
                                      child: Text(
                                        '$monthName ${_visibleMonth.year}',
                                        textAlign: TextAlign.center,
                                        style: AppTheme.display(
                                          color: context.appOnSurface,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 19,
                                        ),
                                      ),
                                    ),
                                    _MonthArrowButton(
                                      tooltip: 'Sonraki ay',
                                      icon: Icons.chevron_right_rounded,
                                      onPressed: isCurrentMonth
                                          ? null
                                          : () => _changeMonth(1),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: const [
                                    'Pt',
                                    'Sa',
                                    'Ça',
                                    'Pe',
                                    'Cu',
                                    'Ct',
                                    'Pz',
                                  ]
                                      .map((day) => Expanded(
                                            child: Center(
                                              child: Text(
                                                day,
                                                style: AppTheme.font(
                                                  color: context
                                                      .appOnSurfaceMuted,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ))
                                      .toList(),
                                ),
                                const SizedBox(height: 8),
                                overviewAsync.when(
                                  loading: () => const SizedBox(
                                    height: 240,
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  ),
                                  error: (_, __) => const SizedBox(
                                    height: 240,
                                    child: Center(
                                      child: Text('Takvim yüklenemedi.'),
                                    ),
                                  ),
                                  data: (overview) => _MonthGrid(
                                    month: _visibleMonth,
                                    today: today,
                                    selectedDate: _selectedDate,
                                    wordDates: overview.wordDates,
                                    dialogueDates: overview.dialogueDates,
                                    freezeDays: freezeDays,
                                    onSelect: _selectOrOpenDate,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Divider(
                                  height: 1,
                                  color: context.appOutline.withValues(alpha: .6),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 14,
                                  runSpacing: 8,
                                  children: [
                                    const _LegendItem(
                                      color: AppTheme.accent,
                                      label: 'Durak tamamlandı',
                                    ),
                                    const _LegendItem(
                                      color: AppTheme.teal,
                                      label: 'Kelime çalışıldı',
                                    ),
                                    const _LegendItem(
                                      icon: Icons.ac_unit_rounded,
                                      color: AppTheme.accent,
                                      label: 'Seri koruyucu',
                                    ),
                                    _LegendItem(
                                      ringColor: context.heroAccent,
                                      label: 'Bugün',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _SelectedDayPreviewCard(
                          date: _selectedDate,
                          isFreezeDay: freezeDays.contains(selectedKey),
                          dataAsync: selectedDayAsync,
                          onOpenDay: () => _openDate(_selectedDate),
                        ),
                      ],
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

class _StreakHeroCard extends StatelessWidget {
  const _StreakHeroCard({
    required this.streak,
    required this.goalCompletedToday,
    required this.monthActiveDays,
    required this.monthCompletedStops,
    required this.totalActiveDays,
    required this.freezeCount,
    this.onTapFriends,
  });

  final int streak;
  final bool goalCompletedToday;
  final int? monthActiveDays;
  final int? monthCompletedStops;
  final int? totalActiveDays;
  final int? freezeCount;
  final VoidCallback? onTapFriends;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final accent = context.heroAccent;
    final rule = AppTheme.accent.withValues(alpha: .28);
    final statusText = goalCompletedToday
        ? 'Bugünün durağı tamamlandı, serin güvende.'
        : streak > 0
            ? 'Bugünün durağını bitir, serini koru.'
            : 'İlk durağını bitirerek serini başlat.';

    return Container(
      decoration: context.heroDecoration(radius: 26),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -46,
            top: -54,
            child: IgnorePointer(
              child: Container(
                width: 165,
                height: 165,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color:
                        AppTheme.accent.withValues(alpha: isDark ? .14 : .22),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: -14,
            top: -22,
            child: IgnorePointer(
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color:
                        AppTheme.accent.withValues(alpha: isDark ? .10 : .16),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: AppTheme.streakGradient,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.accent.withValues(alpha: .28),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.local_fire_department_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const GoldEyebrow('GÜNCEL SERİ'),
                          const SizedBox(height: 2),
                          Text(
                            '$streak gün',
                            style: AppTheme.display(
                              fontSize: 28,
                              height: 1.05,
                              fontWeight: FontWeight.w700,
                              color: context.heroFg,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (freezeCount != null)
                      InkWell(
                        onTap: onTapFriends,
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 7),
                          decoration: BoxDecoration(
                            color: context.appSurface.withValues(alpha: .72),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AppTheme.accent.withValues(alpha: .4),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.ac_unit_rounded,
                                  size: 14, color: accent),
                              const SizedBox(width: 5),
                              Text(
                                '$freezeCount',
                                style: AppTheme.font(
                                  color: accent,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  statusText,
                  style: TextStyle(
                    color: goalCompletedToday
                        ? (isDark ? AppTheme.teal : AppTheme.tealDark)
                        : context.heroFgSoft,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.only(top: 12),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: rule)),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        _HeroStat(
                          value: monthActiveDays == null
                              ? '—'
                              : '$monthActiveDays gün',
                          label: 'bu ay aktif',
                        ),
                        VerticalDivider(width: 1, thickness: 1, color: rule),
                        _HeroStat(
                          value: monthCompletedStops == null
                              ? '—'
                              : '$monthCompletedStops durak',
                          label: 'bu ay tamamlandı',
                        ),
                        VerticalDivider(width: 1, thickness: 1, color: rule),
                        _HeroStat(
                          value: totalActiveDays == null
                              ? '—'
                              : '$totalActiveDays gün',
                          label: 'toplam çalışma',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.font(
              color: context.heroFg,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.heroFgSoft,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthArrowButton extends StatelessWidget {
  const _MonthArrowButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: context.appSurfaceVariant,
        disabledBackgroundColor:
            context.appSurfaceVariant.withValues(alpha: .45),
        foregroundColor: context.appOnSurface,
        disabledForegroundColor:
            context.appOnSurfaceMuted.withValues(alpha: .45),
        minimumSize: const Size(38, 38),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      icon: Icon(icon, size: 22),
    );
  }
}

class _SelectedDayPreviewCard extends StatelessWidget {
  const _SelectedDayPreviewCard({
    required this.date,
    required this.isFreezeDay,
    required this.dataAsync,
    required this.onOpenDay,
  });

  final DateTime date;
  final bool isFreezeDay;
  final AsyncValue<StudyHistoryDayData> dataAsync;
  final VoidCallback onOpenDay;

  @override
  Widget build(BuildContext context) {
    return AppSurfaceCard(
      radius: 22,
      onTap: onOpenDay,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: dataAsync.when(
          loading: () => const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(width: 120, height: 11),
              SizedBox(height: 10),
              SkeletonBox(width: 180, height: 20),
              SizedBox(height: 12),
              SkeletonBox(height: 44),
            ],
          ),
          error: (_, __) => Row(
            children: [
              Expanded(
                child: Text(
                  '${_dateLabel(date)} kayıtları yüklenemedi.',
                  style: TextStyle(
                      color: context.appOnSurfaceVariant, fontSize: 13),
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  color: context.appOnSurfaceMuted),
            ],
          ),
          data: (data) {
            final visibleWords = data.words
                .where((item) =>
                    item.word.contentType != LearningContentType.collocation)
                .toList();
            final known =
                visibleWords.where((item) => item.remembered == true).length;
            final hasAny = visibleWords.isNotEmpty ||
                data.dialogues.isNotEmpty ||
                data.memoryGame != null;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const GoldEyebrow('SEÇİLİ GÜN'),
                          const SizedBox(height: 3),
                          Text(
                            _dateLabel(date),
                            style: AppTheme.display(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: context.appOnSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                        color: hasAny
                            ? AppTheme.accent.withValues(alpha: .14)
                            : context.appSurfaceVariant,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: hasAny
                              ? AppTheme.accent.withValues(alpha: .42)
                              : context.appOutline,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            hasAny ? 'Detayı gör' : 'Günü aç',
                            style: AppTheme.font(
                              color: hasAny
                                  ? context.heroAccent
                                  : context.appOnSurfaceVariant,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 14,
                            color: hasAny
                                ? context.heroAccent
                                : context.appOnSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (!hasAny)
                  Text(
                    isFreezeDay
                        ? 'Bu gün çalışma yok ama seri koruyucu ile serin korundu.'
                        : 'Bu tarihte çalışma kaydı yok. Takvimden başka bir gün seçebilirsin.',
                    style: TextStyle(
                      color: context.appOnSurfaceVariant,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  )
                else ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (visibleWords.isNotEmpty)
                        _DayMetricPill(
                          icon: Icons.translate_rounded,
                          label: '${visibleWords.length} kelime ($known doğru)',
                          color: AppTheme.teal,
                        ),
                      if (data.dialogues.isNotEmpty)
                        _DayMetricPill(
                          icon: Icons.forum_outlined,
                          label: '${data.dialogues.length} diyalog',
                          color: context.heroAccent,
                        ),
                      if (data.memoryGame != null)
                        _DayMetricPill(
                          icon: Icons.extension_rounded,
                          label:
                              'Hafıza oyunu · ${data.memoryGame!.correctPairs} eşleşme',
                          color: AppTheme.accentDark,
                        ),
                      if (isFreezeDay)
                        _DayMetricPill(
                          icon: Icons.ac_unit_rounded,
                          label: 'Seri koruyucu',
                          color: context.heroAccent,
                        ),
                    ],
                  ),
                  if (visibleWords.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final item in visibleWords.take(4))
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: context.appSurfaceVariant,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: context.appOutline.withValues(alpha: .8),
                              ),
                            ),
                            child: Text(
                              item.word.word,
                              style: AppTheme.font(
                                color: context.appOnSurface,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        if (visibleWords.length > 4)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 5),
                            child: Text(
                              '+${visibleWords.length - 4}',
                              style: AppTheme.font(
                                color: context.appOnSurfaceMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DayMetricPill extends StatelessWidget {
  const _DayMetricPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDarkMode ? .16 : .1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: .28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTheme.font(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class StudyHistoryDayScreen extends ConsumerWidget {
  const StudyHistoryDayScreen({super.key, required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateKey = DailyReviewRepository.dateKey(date);
    final dataAsync = ref.watch(studyHistoryDayProvider(dateKey));
    final goal = ref.watch(userProfileProvider).valueOrNull?.dailyGoal ?? 10;

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 18, 6),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Takvime dön',
                        onPressed: () => context.pop(),
                        style: IconButton.styleFrom(
                          backgroundColor: context.appSurface,
                          foregroundColor: context.appOnSurface,
                          side: BorderSide(color: context.appOutline),
                        ),
                        icon: const Icon(Icons.arrow_back_rounded, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const GoldEyebrow('GÜNLÜK ÇALIŞMA KAYDI'),
                            const SizedBox(height: 2),
                            Text(
                              _dateLabel(date),
                              style: AppTheme.display(
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                                color: context.appOnSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: dataAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 18),
                      child: SkeletonList(itemCount: 5),
                    ),
                    error: (_, __) => const Padding(
                      padding: EdgeInsets.all(20),
                      child: _HistoryEmpty(
                          message: 'Bu günün kayıtları yüklenemedi.'),
                    ),
                    data: (data) => _HistoryDayContent(
                      data: data,
                      goal: goal,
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

enum _HistoryCategory { vocabulary, phrasalVerbs, dialogues }

class _HistoryDayContent extends StatefulWidget {
  const _HistoryDayContent({required this.data, required this.goal});

  final StudyHistoryDayData data;
  final int goal;

  @override
  State<_HistoryDayContent> createState() => _HistoryDayContentState();
}

class _HistoryDayContentState extends State<_HistoryDayContent> {
  _HistoryCategory? _selectedCategory;

  @override
  Widget build(BuildContext context) {
    final visibleWords = widget.data.words
        .where(
            (item) => item.word.contentType != LearningContentType.collocation)
        .toList();
    // Idioms no longer have their own section; any studied ones are words.
    final vocabulary = visibleWords
        .where((item) =>
            item.word.contentType == LearningContentType.vocabulary ||
            item.word.contentType == LearningContentType.idiom)
        .toList();
    final phrasalVerbs = visibleWords
        .where(
            (item) => item.word.contentType == LearningContentType.phrasalVerb)
        .toList();
    final categories = <_HistoryCategory, int>{
      _HistoryCategory.vocabulary: vocabulary.length,
      _HistoryCategory.phrasalVerbs: phrasalVerbs.length,
      _HistoryCategory.dialogues: widget.data.dialogues.length,
    };
    final availableCategories = categories.entries
        .where((entry) => entry.value > 0)
        .map((entry) => entry.key)
        .toList();
    final isEmpty =
        availableCategories.isEmpty && widget.data.memoryGame == null;
    final selectedCategory = availableCategories.isEmpty
        ? null
        : availableCategories.contains(_selectedCategory)
            ? _selectedCategory
            : availableCategories.first;

    final categoryDetails = switch (selectedCategory) {
      _HistoryCategory.vocabulary => (
          title: 'Kelimeler',
          icon: Icons.translate_rounded,
          count: vocabulary.length,
          children: [
            for (final item in vocabulary)
              _HistoryWordCard(
                item: item,
                onTap: () => context.push(
                  '/learn?wordId=${Uri.encodeComponent(item.word.id)}',
                ),
              ),
          ],
        ),
      _HistoryCategory.phrasalVerbs => (
          title: 'Phrasal Verbs',
          icon: Icons.short_text_rounded,
          count: phrasalVerbs.length,
          children: [
            for (final item in phrasalVerbs)
              _HistoryWordCard(
                item: item,
                onTap: () => context.push(
                  '/learn?wordId=${Uri.encodeComponent(item.word.id)}&type=phrasal_verb',
                ),
              ),
          ],
        ),
      _HistoryCategory.dialogues => (
          title: 'Diyaloglar',
          icon: Icons.chat_bubble_outline_rounded,
          count: widget.data.dialogues.length,
          children: [
            for (final dialogue in widget.data.dialogues)
              _HistoryDialogueCard(
                dialogue: dialogue,
                onTap: () => context.push(
                  '/dialogues/${Uri.encodeComponent(dialogue.id)}',
                ),
              ),
          ],
        ),
      null => null,
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isEmpty)
            const _HistoryEmpty(
                message:
                    'Bu tarihte çalışma yapılmamış. Takvimden başka bir güne dokunabilirsin.')
          else ...[
            if (visibleWords.isNotEmpty ||
                widget.data.dialogues.isNotEmpty ||
                widget.data.memoryGame != null) ...[
              _DaySummary(
                items: visibleWords,
                dialogueCount: widget.data.dialogues.length,
                memoryGame: widget.data.memoryGame,
              ),
              const SizedBox(height: 18),
            ],
            if (availableCategories.isNotEmpty) ...[
              const GoldEyebrow('ÇALIŞMA TÜRÜ'),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final category in availableCategories)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _HistoryCategoryTab(
                          category: category,
                          count: categories[category]!,
                          selected: category == selectedCategory,
                          onTap: () => setState(() {
                            _selectedCategory = category;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (categoryDetails case final details?)
                _HistoryCategorySection(
                  title: details.title,
                  icon: details.icon,
                  count: details.count,
                  children: details.children,
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _HistoryCategoryTab extends StatelessWidget {
  const _HistoryCategoryTab({
    required this.category,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final _HistoryCategory category;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final accent = context.heroAccent;
    final (label, icon) = switch (category) {
      _HistoryCategory.vocabulary => ('Kelimeler', Icons.translate_rounded),
      _HistoryCategory.phrasalVerbs => (
          'Phrasal verbs',
          Icons.short_text_rounded
        ),
      _HistoryCategory.dialogues => (
          'Diyaloglar',
          Icons.chat_bubble_outline_rounded
        ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: selected ? const [] : context.appCardShadow,
      ),
      child: Material(
        color: selected
            ? (isDark ? const Color(0xFF2E2716) : AppTheme.accentLight)
            : context.appSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected
                ? AppTheme.accent
                : context.appOutline.withValues(alpha: .75),
            width: selected ? 1.4 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon,
                    size: 16,
                    color: selected ? accent : context.appOnSurfaceVariant),
                const SizedBox(width: 7),
                Text(label,
                    style: AppTheme.font(
                      color: selected ? accent : context.appOnSurface,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    )),
                const SizedBox(width: 7),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppTheme.accent.withValues(alpha: .2)
                        : context.appSurfaceVariant,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('$count',
                      style: AppTheme.font(
                        color: selected ? accent : context.appOnSurfaceMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      )),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryCategorySection extends StatelessWidget {
  const _HistoryCategorySection({
    required this.title,
    required this.icon,
    required this.count,
    required this.children,
  });

  final String title;
  final IconData icon;
  final int count;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: context.heroAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title,
                      style: AppTheme.display(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: context.appOnSurface)),
                ),
                Text('$count',
                    style: AppTheme.font(
                        color: context.appOnSurfaceMuted,
                        fontWeight: FontWeight.w800,
                        fontSize: 12)),
              ],
            ),
            const SizedBox(height: 10),
            if (children.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
                child: Text('Bu kategoride çalışma yok.',
                    style: TextStyle(
                        color: context.appOnSurfaceMuted, fontSize: 12)),
              )
            else
              ...children.map((child) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: child,
                  )),
          ],
        ),
      );
}

class _HistoryDialogueCard extends StatelessWidget {
  const _HistoryDialogueCard({required this.dialogue, required this.onTap});

  final Dialogue dialogue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppSurfaceCard(
        radius: 18,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppTheme.accent.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(Icons.forum_outlined,
                    size: 18, color: context.heroAccent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(dialogue.titleEn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.font(
                            color: context.appOnSurface,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(dialogue.titleTr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.appOnSurfaceVariant,
                            fontSize: 12.5)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: context.appSurfaceVariant,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(dialogue.level,
                    style: AppTheme.font(
                        color: context.heroAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded,
                  color: context.appOnSurfaceMuted, size: 20),
            ],
          ),
        ),
      );
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.today,
    required this.selectedDate,
    required this.wordDates,
    required this.dialogueDates,
    required this.freezeDays,
    required this.onSelect,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selectedDate;
  final Map<String, int> wordDates;
  final Map<String, int> dialogueDates;
  final Set<String> freezeDays;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leadingCells = DateTime(month.year, month.month, 1).weekday - 1;
    final cellCount = ((leadingCells + daysInMonth + 6) ~/ 7) * 7;
    final isDark = context.isDarkMode;
    final accent = context.heroAccent;
    final todayOnly = DateTime(today.year, today.month, today.day);

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cellCount,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisExtent: 46,
      ),
      itemBuilder: (context, index) {
        final day = index - leadingCells + 1;
        if (day < 1 || day > daysInMonth) return const SizedBox.shrink();
        final date = DateTime(month.year, month.month, day);
        final key = DailyReviewRepository.dateKey(date);
        final hasDialogue = (dialogueDates[key] ?? 0) > 0;
        final hasWords = (wordDates[key] ?? 0) > 0;
        final isFrozen = !hasDialogue && freezeDays.contains(key);
        final isSelected = _sameDate(date, selectedDate);
        final isToday = _sameDate(date, today);
        final isFuture = date.isAfter(todayOnly);

        final Color fillColor;
        if (isSelected) {
          fillColor = isDark ? AppTheme.primaryOnDark : AppTheme.accent;
        } else if (hasDialogue) {
          fillColor = AppTheme.accent.withValues(alpha: isDark ? .22 : .2);
        } else if (hasWords) {
          fillColor = AppTheme.teal.withValues(alpha: isDark ? .18 : .13);
        } else if (isFrozen) {
          fillColor = AppTheme.accent.withValues(alpha: isDark ? .14 : .12);
        } else {
          fillColor = Colors.transparent;
        }

        final Color borderColor;
        if (isSelected) {
          borderColor = isDark ? AppTheme.primaryOnDark : AppTheme.accent;
        } else if (isToday) {
          borderColor = accent;
        } else if (hasDialogue) {
          borderColor = AppTheme.accent.withValues(alpha: .55);
        } else if (isFrozen) {
          borderColor = AppTheme.accent.withValues(alpha: .42);
        } else {
          borderColor = Colors.transparent;
        }

        final textColor = isSelected
            ? (isDark ? const Color(0xFF1A1405) : AppTheme.onGold)
            : isFuture
                ? context.appOnSurfaceMuted.withValues(alpha: .55)
                : context.appOnSurface;

        return Center(
          child: Material(
            color: fillColor,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: isFuture ? null : () => onSelect(date),
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: borderColor,
                    width: isToday && !isSelected ? 1.6 : 1.1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$day',
                      style: AppTheme.font(
                        color: textColor,
                        fontWeight: isSelected ||
                                isToday ||
                                hasDialogue ||
                                hasWords
                            ? FontWeight.w800
                            : FontWeight.w500,
                        fontSize: 13,
                        height: 1.1,
                      ),
                    ),
                    if (!isSelected && isFrozen)
                      Icon(
                        Icons.ac_unit_rounded,
                        size: 9,
                        color: accent,
                      )
                    else if (!isSelected && (hasDialogue || hasWords)) ...[
                      const SizedBox(height: 2),
                      Container(
                        width: 4.5,
                        height: 4.5,
                        decoration: BoxDecoration(
                          color: hasDialogue ? AppTheme.accent : AppTheme.teal,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DaySummary extends StatelessWidget {
  const _DaySummary({
    required this.items,
    required this.dialogueCount,
    this.memoryGame,
  });

  final List<DailyStudyHistoryItem> items;
  final int dialogueCount;
  final MemoryGameCompletionSummary? memoryGame;

  @override
  Widget build(BuildContext context) {
    final known = items.where((item) => item.remembered == true).length;
    final missed = items.where((item) => item.remembered == false).length;
    final unrecorded = items.length - known - missed;
    final answered = known + missed;
    final accuracy = answered == 0 ? null : (known / answered * 100).round();

    return Container(
      decoration: context.heroDecoration(radius: 22),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const GoldEyebrow('GÜNÜN ÖZETİ'),
              const Spacer(),
              if (accuracy != null)
                Text(
                  '%$accuracy doğruluk',
                  style: AppTheme.font(
                    color: context.heroAccent,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (items.isNotEmpty) ...[
            Text(
              '${items.length} kelime çalışıldı',
              style: AppTheme.display(
                color: context.heroFg,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (answered > 0) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: known / answered,
                  minHeight: 5,
                  backgroundColor: context.heroTrack,
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(AppTheme.teal),
                ),
              ),
            ],
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (items.isNotEmpty) ...[
                _DayMetricPill(
                  icon: Icons.check_circle_rounded,
                  label: '$known bildin',
                  color: AppTheme.teal,
                ),
                _DayMetricPill(
                  icon: Icons.refresh_rounded,
                  label: '$missed bilemedin',
                  color: AppTheme.coral,
                ),
                if (unrecorded > 0)
                  _DayMetricPill(
                    icon: Icons.remove_circle_outline_rounded,
                    label: '$unrecorded kayıtsız',
                    color: context.appOnSurfaceVariant,
                  ),
              ],
              if (dialogueCount > 0)
                _DayMetricPill(
                  icon: Icons.forum_outlined,
                  label: '$dialogueCount diyalog',
                  color: context.heroAccent,
                ),
              if (memoryGame != null)
                _DayMetricPill(
                  icon: Icons.extension_rounded,
                  label:
                      'Hafıza oyunu · ${memoryGame!.correctPairs} eşleşme (${memoryGame!.wrongAttempts} hata)',
                  color: AppTheme.accentDark,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryWordCard extends StatelessWidget {
  const _HistoryWordCard({required this.item, required this.onTap});

  final DailyStudyHistoryItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = item.remembered == null
        ? 'Kayıt yok'
        : item.remembered!
            ? 'Bildin'
            : 'Bilemedin';
    final color = item.remembered == true
        ? AppTheme.teal
        : item.remembered == false
            ? AppTheme.coral
            : context.appOnSurfaceVariant;
    return AppSurfaceCard(
      radius: 18,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.word.word,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.font(
                          color: context.appOnSurface,
                          fontWeight: FontWeight.w700,
                          fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(item.word.meaningTr,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: context.appOnSurfaceVariant, fontSize: 12.5)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.withValues(
                        alpha: context.isDarkMode ? .18 : .12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(label,
                      style: AppTheme.font(
                          color: color,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 4),
                Text(item.isNew ? 'Yeni kelime' : 'Tekrar',
                    style: TextStyle(
                        color: context.appOnSurfaceMuted, fontSize: 10)),
              ],
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded,
                color: context.appOnSurfaceMuted, size: 20),
          ],
        ),
      ),
    );
  }
}

class _HistoryEmpty extends StatelessWidget {
  const _HistoryEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => AppSurfaceCard(
        radius: 20,
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.appOnSurfaceVariant,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ),
      );
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.label,
    this.color,
    this.ringColor,
    this.icon,
  });

  final String label;
  final Color? color;
  final Color? ringColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null)
          Icon(icon, size: 12, color: color)
        else if (ringColor != null)
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: ringColor!, width: 1.6),
            ),
          )
        else
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            color: context.appOnSurfaceVariant,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

bool _sameDate(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _dateLabel(DateTime date) =>
    '${date.day} ${_monthNames[date.month - 1]} ${date.year}';

const _monthNames = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];
