import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/dialogue.dart';
import '../../data/models/learning_content_type.dart';
import '../../data/repositories/daily_review_repository.dart';
import '../../database/database_helper.dart';

final studyHistoryDatesProvider =
    FutureProvider.autoDispose<Map<String, int>>((ref) async {
  final wordDates =
      await DailyReviewRepository(DatabaseHelper()).getStudyDateCounts();
  final dialogueDates = await ref
      .watch(dialogueRepositoryProvider)
      .getCompletedDialogueDateCounts();
  return {
    ...wordDates,
    for (final entry in dialogueDates.entries)
      entry.key: (wordDates[entry.key] ?? 0) + entry.value,
  };
});

class StudyHistoryDayData {
  const StudyHistoryDayData({required this.words, required this.dialogues});

  final List<DailyStudyHistoryItem> words;
  final List<Dialogue> dialogues;
}

final studyHistoryDayProvider = FutureProvider.autoDispose
    .family<StudyHistoryDayData, String>((ref, dateKey) async {
  final date = DateTime.tryParse(dateKey) ?? DateTime.now();
  final dialogueRepository = ref.watch(dialogueRepositoryProvider);
  final words = await DailyReviewRepository(DatabaseHelper())
      .getStudyHistoryForDate(date);
  final dialogues = await dialogueRepository.getCompletedDialoguesForDate(date);
  return StudyHistoryDayData(words: words, dialogues: dialogues);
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

  void _changeMonth(int amount) {
    setState(() {
      _visibleMonth =
          DateTime(_visibleMonth.year, _visibleMonth.month + amount);
      _selectedDate = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final datesAsync = ref.watch(studyHistoryDatesProvider);
    final streak = ref.watch(dailyStudyStreakProvider).valueOrNull?.count ?? 0;
    final goal = ref.watch(userProfileProvider).valueOrNull?.dailyGoal ?? 10;
    final today = DateTime.now();
    final monthName = _monthNames[_visibleMonth.month - 1];
    final monthPrefix =
        '${_visibleMonth.year.toString().padLeft(4, '0')}-${_visibleMonth.month.toString().padLeft(2, '0')}-';

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 20, 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Geri',
                        onPressed: () => context.pop(),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      const SizedBox(width: 4),
                      Text('Çalışma geçmişim',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _SummaryCard(
                                icon: Icons.local_fire_department_rounded,
                                label: 'GÜNCEL SERİ',
                                value: '$streak gün',
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: datesAsync.when(
                                loading: () => const _SummaryCard(
                                  icon: Icons.calendar_month_rounded,
                                  label: 'BU AY',
                                  value: '…',
                                ),
                                error: (_, __) => const _SummaryCard(
                                  icon: Icons.calendar_month_rounded,
                                  label: 'BU AY',
                                  value: '—',
                                ),
                                data: (dates) => _SummaryCard(
                                  icon: Icons.calendar_month_rounded,
                                  label: 'BU AY',
                                  value:
                                      '${dates.keys.where((key) => key.startsWith(monthPrefix)).length} gün',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                          decoration: BoxDecoration(
                            color: context.appSurface,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  IconButton(
                                    tooltip: 'Önceki ay',
                                    onPressed: () => _changeMonth(-1),
                                    icon:
                                        const Icon(Icons.chevron_left_rounded),
                                  ),
                                  Expanded(
                                    child: Text(
                                        '$monthName ${_visibleMonth.year}',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                            color: context.appOnSurface,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 16)),
                                  ),
                                  IconButton(
                                    tooltip: 'Sonraki ay',
                                    onPressed: _visibleMonth.year ==
                                                today.year &&
                                            _visibleMonth.month == today.month
                                        ? null
                                        : () => _changeMonth(1),
                                    icon:
                                        const Icon(Icons.chevron_right_rounded),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: const [
                                  'P',
                                  'S',
                                  'Ç',
                                  'P',
                                  'C',
                                  'C',
                                  'P'
                                ]
                                    .map((day) => Expanded(
                                          child: Center(
                                            child: Text(day,
                                                style: const TextStyle(
                                                    color: AppTheme.textMuted,
                                                    fontSize: 10,
                                                    fontWeight:
                                                        FontWeight.w800)),
                                          ),
                                        ))
                                    .toList(),
                              ),
                              const SizedBox(height: 8),
                              datesAsync.when(
                                loading: () => const SizedBox(
                                  height: 224,
                                  child: Center(
                                      child: CircularProgressIndicator()),
                                ),
                                error: (_, __) => const SizedBox(
                                  height: 224,
                                  child: Center(
                                      child: Text('Takvim yüklenemedi.')),
                                ),
                                data: (dates) => _MonthGrid(
                                  month: _visibleMonth,
                                  today: today,
                                  selectedDate: _selectedDate,
                                  studyDates: dates,
                                  onSelect: _openDate,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  _LegendDot(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary),
                                  const SizedBox(width: 6),
                                  Text('Çalışma yaptığın gün',
                                      style: TextStyle(
                                          color: context.appOnSurfaceVariant,
                                          fontSize: 11)),
                                  const Spacer(),
                                  Text('Hedef: $goal kelime/gün',
                                      style: TextStyle(
                                          color: context.appOnSurfaceMuted,
                                          fontSize: 10)),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: Text(
                            'Bir gün seçerek o gün yaptığın çalışmaları gör.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: context.appOnSurfaceMuted,
                              fontSize: 12,
                            ),
                          ),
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
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 20, 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Takvime dön',
                        onPressed: () => context.pop(),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          _dateLabel(date),
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: dataAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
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

enum _HistoryCategory { idioms, vocabulary, phrasalVerbs, dialogues }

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
    final idioms = visibleWords
        .where((item) => item.word.contentType == LearningContentType.idiom)
        .toList();
    final vocabulary = visibleWords
        .where(
            (item) => item.word.contentType == LearningContentType.vocabulary)
        .toList();
    final phrasalVerbs = visibleWords
        .where(
            (item) => item.word.contentType == LearningContentType.phrasalVerb)
        .toList();
    final categories = <_HistoryCategory, int>{
      _HistoryCategory.idioms: idioms.length,
      _HistoryCategory.vocabulary: vocabulary.length,
      _HistoryCategory.phrasalVerbs: phrasalVerbs.length,
      _HistoryCategory.dialogues: widget.data.dialogues.length,
    };
    final availableCategories = categories.entries
        .where((entry) => entry.value > 0)
        .map((entry) => entry.key)
        .toList();
    final isEmpty = availableCategories.isEmpty;
    final selectedCategory = availableCategories.contains(_selectedCategory)
        ? _selectedCategory
        : null;

    final categoryDetails = switch (selectedCategory) {
      _HistoryCategory.idioms => (
          title: 'Deyimler',
          icon: Icons.lightbulb_outline_rounded,
          count: idioms.length,
          children: [
            for (final item in idioms)
              _HistoryWordCard(
                item: item,
                onTap: () => context.push(
                  '/learn?wordId=${Uri.encodeComponent(item.word.id)}&type=idiom',
                ),
              ),
          ],
        ),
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
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isEmpty)
            const _HistoryEmpty(
                message:
                    'Bu tarihte çalışma yapılmamış. Takvimden başka bir güne dokunabilirsin.')
          else ...[
            if (visibleWords.isNotEmpty) ...[
              _DaySummary(items: visibleWords, goal: widget.goal),
              const SizedBox(height: 18),
            ],
            Text('Çalışma türü',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 9),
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
                          _selectedCategory =
                              _selectedCategory == category ? null : category;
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
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 12),
                child: Text(
                  'Yaptığın çalışmaları görmek için bir tür seç.',
                  style:
                      TextStyle(color: context.appOnSurfaceMuted, fontSize: 12),
                ),
              ),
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
    final scheme = Theme.of(context).colorScheme;
    final (label, icon) = switch (category) {
      _HistoryCategory.idioms => ('Deyimler', Icons.lightbulb_outline_rounded),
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
    return Material(
      color: selected ? scheme.primaryContainer : context.appSurface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  size: 17,
                  color:
                      selected ? scheme.primary : context.appOnSurfaceVariant),
              const SizedBox(width: 7),
              Text(label,
                  style: TextStyle(
                    color: selected ? scheme.primary : context.appOnSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  )),
              const SizedBox(width: 7),
              Text('$count',
                  style: TextStyle(
                    color:
                        selected ? scheme.primary : context.appOnSurfaceMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  )),
            ],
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
                Icon(icon,
                    size: 18, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w900)),
                ),
                Text('$count',
                    style: TextStyle(
                        color: context.appOnSurfaceMuted,
                        fontWeight: FontWeight.w800,
                        fontSize: 12)),
              ],
            ),
            const SizedBox(height: 9),
            if (children.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
                child: Text('Bu kategoride çalışma yok.',
                    style: TextStyle(
                        color: context.appOnSurfaceMuted, fontSize: 12)),
              )
            else
              ...children.map((child) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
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
  Widget build(BuildContext context) => Material(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(dialogue.titleEn,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: context.appOnSurface,
                              fontSize: 14,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(dialogue.titleTr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: context.appOnSurfaceVariant,
                              fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(dialogue.level,
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800)),
                Icon(Icons.chevron_right_rounded,
                    color: context.appOnSurfaceMuted, size: 19),
              ],
            ),
          ),
        ),
      );
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.today,
    required this.selectedDate,
    required this.studyDates,
    required this.onSelect,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selectedDate;
  final Map<String, int> studyDates;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leadingCells = DateTime(month.year, month.month, 1).weekday - 1;
    final cellCount = ((leadingCells + daysInMonth + 6) ~/ 7) * 7;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cellCount,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisExtent: 40,
      ),
      itemBuilder: (context, index) {
        final day = index - leadingCells + 1;
        if (day < 1 || day > daysInMonth) return const SizedBox.shrink();
        final date = DateTime(month.year, month.month, day);
        final key = DailyReviewRepository.dateKey(date);
        final didStudy = (studyDates[key] ?? 0) > 0;
        final isSelected = _sameDate(date, selectedDate);
        final isToday = _sameDate(date, today);
        final isFuture =
            date.isAfter(DateTime(today.year, today.month, today.day));
        final primary = Theme.of(context).colorScheme.primary;
        return Center(
          child: Material(
            color: isSelected
                ? primary
                : didStudy
                    ? primary.withValues(alpha: .15)
                    : Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: isFuture ? null : () => onSelect(date),
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected
                        ? primary
                        : isToday
                            ? primary
                            : Colors.transparent,
                    width: isToday && !isSelected ? 1.4 : 1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('$day',
                        style: TextStyle(
                            color: isSelected
                                ? Theme.of(context).colorScheme.onPrimary
                                : isFuture
                                    ? context.appOnSurfaceMuted
                                    : context.appOnSurface,
                            fontWeight: didStudy || isSelected || isToday
                                ? FontWeight.w900
                                : FontWeight.w500,
                            fontSize: 12)),
                    if (didStudy && !isSelected)
                      Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                            color: primary, shape: BoxShape.circle),
                      ),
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

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: context.appSurface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary, size: 18),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(
                          color: context.appOnSurfaceMuted,
                          fontSize: 8,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(value,
                      style: TextStyle(
                          color: context.appOnSurface,
                          fontWeight: FontWeight.w900,
                          fontSize: 15)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _DaySummary extends StatelessWidget {
  const _DaySummary({required this.items, required this.goal});

  final List<DailyStudyHistoryItem> items;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final known = items.where((item) => item.remembered == true).length;
    final missed = items.where((item) => item.remembered == false).length;
    final unrecorded = items.length - known - missed;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        children: [
          Text('${items.length} kelime çalışıldı',
              style: TextStyle(
                  color: context.appOnSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w800)),
          Text('$known bildin',
              style: const TextStyle(
                  color: AppTheme.teal,
                  fontSize: 11,
                  fontWeight: FontWeight.w700)),
          Text('$missed bilemedin',
              style: const TextStyle(
                  color: AppTheme.accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w700)),
          if (unrecorded > 0)
            Text('$unrecorded cevap kaydı yok',
                style: TextStyle(
                    color: context.appOnSurfaceMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700)),
          Text('${(items.length / goal).clamp(0.0, 1.0) * 100 ~/ 1}% hedef',
              style: TextStyle(
                  color: context.appOnSurfaceVariant,
                  fontSize: 11,
                  fontWeight: FontWeight.w700)),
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
        ? 'Cevap kaydı yok'
        : item.remembered!
            ? 'Bildin'
            : 'Bilemedin';
    final color = item.remembered == true
        ? AppTheme.teal
        : item.remembered == false
            ? AppTheme.accent
            : context.appOnSurfaceVariant;
    return Material(
      color: context.appSurface,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.word.word,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.appOnSurface,
                            fontWeight: FontWeight.w800,
                            fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(item.word.meaningTr,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.appOnSurfaceVariant, fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(label,
                      style: TextStyle(
                          color: color,
                          fontSize: 10,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(item.isNew ? 'Yeni' : 'Tekrar',
                      style: TextStyle(
                          color: context.appOnSurfaceMuted, fontSize: 9)),
                ],
              ),
              const SizedBox(width: 3),
              Icon(Icons.chevron_right_rounded,
                  color: context.appOnSurfaceMuted, size: 19),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryEmpty extends StatelessWidget {
  const _HistoryEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: context.appSurface,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Text(message,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.appOnSurfaceVariant, fontSize: 12)),
      );
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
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
