import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/providers.dart';
import '../../core/services/memory_game_reminder_service.dart';
import '../../core/theme/app_theme.dart';
import '../../data/repositories/daily_review_repository.dart';
import '../../database/database_helper.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);
    final todayStudiedWordCountAsync = ref.watch(todayStudiedWordCountProvider);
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
    final userLevel = profile?.level ?? 'A1';
    final todayStudiedWordCount = todayStudiedWordCountAsync.valueOrNull ?? 0;
    final streak = streakAsync.valueOrNull;
    final dailyGoal = profile?.dailyGoal ?? 10;
    final isGoalReached = todayStudiedWordCount >= dailyGoal;

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 840),
            child: CustomScrollView(
              slivers: [
                // ── Üst Başlık & Karşılama ─────────────────────────────────
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'WordUp Daily',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
                            ),
                            InkWell(
                              onTap: () =>
                                  context.push('/level-selection/edit'),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primary
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary
                                        .withValues(alpha: 0.3),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.school_outlined,
                                      size: 14,
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '$userLevel Seviyesi',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                    ),
                                    const SizedBox(width: 3),
                                    Icon(
                                      Icons.edit_outlined,
                                      size: 12,
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          firstName.isEmpty
                              ? '$greeting 👋'
                              : '$greeting, $firstName 👋',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Günde birkaç dakika ile kalıcı İngilizce kelime dağarcığı edin.',
                          style: TextStyle(
                            color: context.appOnSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => _showHowItWorks(context),
                            icon: const Icon(Icons.info_outline_rounded,
                                size: 16),
                            label: const Text('Nasıl çalışır?'),
                            style: TextButton.styleFrom(
                              foregroundColor:
                                  Theme.of(context).colorScheme.primary,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ),
                      ],
                    ).animate().fadeIn(duration: 350.ms),
                  ),
                ),

                // ── Günlük Hedef & Seri Kartı ──────────────────────────────
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 0),
                  sliver: SliverToBoxAdapter(
                    child: _StatsRow(
                      dailyGoal: dailyGoal,
                      todayStudiedWordCount: todayStudiedWordCount,
                      streakCount: streak?.count ?? 0,
                      goalCompletedToday: streak?.goalCompletedToday ?? false,
                      studyDateKeys: streak?.studyDateKeys ?? const {},
                    ),
                  ),
                ),

                // ── Tek ve belirgin günlük çalışma eylemi ───────────────────
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bugün ne çalışmak istersin?',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                        const SizedBox(height: 3),
                        const SizedBox(height: 12),

                        // 1. ADIM KARTI: Flaş Kartlarla Çalış
                        _ActionRouteCard(
                          stepBadge: 'GÜNLÜK HEDEF',
                          badgeColor: Theme.of(context).colorScheme.primary,
                          title: isGoalReached
                              ? 'Bugünkü hedefini tamamladın!'
                              : 'Günün kelimelerini öğren',
                          subtitle: isGoalReached
                              ? 'İstersen birkaç kelime daha çalışabilirsin.'
                              : 'Kısa bir seansla yeni kelimeleri öğren ve tekrar et.',
                          progressText:
                              '$todayStudiedWordCount / $dailyGoal kelime çalışıldı',
                          buttonText: isGoalReached
                              ? 'Ekstra Kelime Çalış'
                              : 'Kelimeleri Çalışmaya Başla',
                          icon: Icons.style_rounded,
                          isPrimary: true,
                          onTap: () => context.go('/learn'),
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Günlük kelime kuyruğu ──────────────────────────────────
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 0),
                  sliver: SliverToBoxAdapter(
                    child: _WordQueueSummary(
                      reviewCount: groupCountsAsync.valueOrNull?['review'],
                      todayStudiedWordCount: todayStudiedWordCount,
                      onReviewTap: () => context.go('/learn?mode=review'),
                      onNewTap: () => context.go('/words?group=daily'),
                      onAllTap: () => context.go('/words'),
                    ).animate().fadeIn(delay: 100.ms, duration: 350.ms),
                  ),
                ),

                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
                  sliver: SliverToBoxAdapter(
                    child: _MemoryGameCard(
                      onTap: () => context.go('/evening-test'),
                    ).animate().fadeIn(delay: 140.ms, duration: 350.ms),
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

void _showHowItWorks(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
        decoration: BoxDecoration(
          color: context.appSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: context.appOutline,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'WordUp Daily nasıl çalışır?',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: context.appOnSurface,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'Her gün birkaç dakikada yeni kelimeler öğren, öğrendiklerini unutma.',
              style: TextStyle(color: context.appOnSurfaceVariant, height: 1.4),
            ),
            const SizedBox(height: 20),
            const _HowItWorksStep(
              number: '1',
              icon: Icons.style_rounded,
              title: 'Günün kelimelerini öğren',
              detail:
                  'Kelime kartlarını incele, anlamını tahmin et ve telaffuzunu dinle.',
            ),
            const SizedBox(height: 16),
            const _HowItWorksStep(
              number: '2',
              icon: Icons.replay_rounded,
              title: 'Kısa tekrarlarla pekiştir',
              detail:
                  'Öğrendiğin kelimeler, hatırlaman gereken zamanda tekrar karşına çıkar.',
            ),
            const SizedBox(height: 16),
            const _HowItWorksStep(
              number: '3',
              icon: Icons.trending_up_rounded,
              title: 'İlerlemeni takip et',
              detail:
                  'Günlük hedefini tamamla, kelime dağarcığını ve çalışma serini gör.',
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Anladım'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _HowItWorksStep extends StatelessWidget {
  const _HowItWorksStep({
    required this.number,
    required this.icon,
    required this.title,
    required this.detail,
  });

  final String number;
  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color:
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon,
                size: 19, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$number. $title',
                    style: TextStyle(
                      color: context.appOnSurface,
                      fontWeight: FontWeight.w700,
                    )),
                const SizedBox(height: 3),
                Text(detail,
                    style: TextStyle(
                      color: context.appOnSurfaceVariant,
                      fontSize: 13,
                      height: 1.35,
                    )),
              ],
            ),
          ),
        ],
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// Eyleme Yönelik Yol Haritası Kartı (_ActionRouteCard)
// ─────────────────────────────────────────────────────────────────────────────

class _ActionRouteCard extends StatelessWidget {
  const _ActionRouteCard({
    required this.stepBadge,
    required this.badgeColor,
    required this.title,
    required this.subtitle,
    required this.progressText,
    required this.buttonText,
    required this.icon,
    required this.isPrimary,
    required this.onTap,
  });

  final String stepBadge;
  final Color badgeColor;
  final String title;
  final String subtitle;
  final String progressText;
  final String buttonText;
  final IconData icon;
  final bool isPrimary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isPrimary
              ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.35)
              : context.appOutline,
          width: isPrimary ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  stepBadge,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: badgeColor,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                progressText,
                style: TextStyle(
                  color: context.appOnSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: badgeColor, size: 23),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: context.appOnSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: context.appOnSurfaceVariant,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: isPrimary
                ? FilledButton.icon(
                    onPressed: onTap,
                    icon: Icon(Icons.arrow_forward_rounded, size: 18),
                    label: Text(
                      buttonText,
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  )
                : OutlinedButton.icon(
                    onPressed: onTap,
                    icon: Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(
                      buttonText,
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.appOnSurface,
                      side: BorderSide(color: context.appOutline, width: 1.2),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _MemoryGameCard extends StatefulWidget {
  const _MemoryGameCard({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_MemoryGameCard> createState() => _MemoryGameCardState();
}

class _MemoryGameCardState extends State<_MemoryGameCard> {
  Timer? _timer;
  bool _reminderDue = false;
  bool _playedToday = false;
  int _todayStudiedWords = 0;
  bool _promptedForTime = false;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
    _timer =
        Timer.periodic(const Duration(minutes: 1), (_) => _refreshStatus());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refreshStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final hour = prefs.getInt(MemoryGameReminderService.hourKey);
    final minute = prefs.getInt(MemoryGameReminderService.minuteKey);
    if ((hour == null || minute == null) && !_promptedForTime) {
      _promptedForTime = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _chooseReminderTime();
      });
    }
    final repository = DailyReviewRepository(DatabaseHelper());
    final played = await repository.hasPlayedMemoryGameToday();
    final studiedWordCount = await repository.getTodayStudyWordCount();
    final now = TimeOfDay.now();
    final due = hour != null &&
        minute != null &&
        (now.hour > hour || (now.hour == hour && now.minute >= minute));
    if (!mounted) return;
    setState(() {
      _playedToday = played;
      _todayStudiedWords = studiedWordCount;
      _reminderDue = due && !played && studiedWordCount >= 2;
    });
  }

  Future<void> _chooseReminderTime() async {
    final prefs = await SharedPreferences.getInstance();
    final initial = TimeOfDay(
      hour: prefs.getInt(MemoryGameReminderService.hourKey) ?? 20,
      minute: prefs.getInt(MemoryGameReminderService.minuteKey) ?? 0,
    );
    if (!mounted) return;
    final selected = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: 'Hafıza oyunu hatırlatma saati',
    );
    if (selected == null) return;
    await prefs.setInt(MemoryGameReminderService.hourKey, selected.hour);
    await prefs.setInt(MemoryGameReminderService.minuteKey, selected.minute);
    try {
      await MemoryGameReminderService.initialize(requestPermission: true);
      await MemoryGameReminderService.scheduleDaily(
        hour: selected.hour,
        minute: selected.minute,
        completedToday: _playedToday,
      );
    } catch (_) {
      // The in-app reminder remains available if system notifications are off.
    }
    if (mounted) _refreshStatus();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.primaryContainer,
      borderRadius: BorderRadius.circular(23),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(23),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(23),
            border: Border.all(color: scheme.primary.withValues(alpha: .24)),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -24,
                top: -35,
                child: Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scheme.primary.withValues(alpha: .07),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Icon(Icons.extension_rounded,
                              color: scheme.onPrimary, size: 23),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _playedToday
                                    ? 'BUGÜN TAMAMLANDI'
                                    : _reminderDue
                                        ? 'GÜNLÜK TEKRAR BEKLİYOR'
                                        : 'GÜNLÜK KELİME OYUNU',
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.1,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _playedToday
                                    ? 'Bugünkü tekrarı tamamladın'
                                    : _reminderDue
                                        ? 'Bugünkü tekrarı yapmadın'
                                        : 'Hafıza oyunuyla pekiştir',
                                style: TextStyle(
                                  color: scheme.onPrimaryContainer,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Hatırlatma saatini ayarla',
                          onPressed: _chooseReminderTime,
                          icon: Icon(Icons.schedule_rounded,
                              color: scheme.primary.withValues(alpha: .82),
                              size: 21),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _reminderDue
                          ? 'Hatırlatma saatin geçti. Bugün çalıştığın $_todayStudiedWords kelimeyi eşleştirip tekrar et.'
                          : _playedToday
                              ? 'Bugünün kelimelerini eşleştirdin. Yeni tekrar yarın hazır olacak.'
                              : 'Bugün çalıştığın kelimeleri doğru anlamlarıyla eşleştir.',
                      style: TextStyle(
                        color: scheme.onPrimaryContainer.withValues(alpha: .78),
                        height: 1.35,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 15),
                    Row(
                      children: [
                        Text(
                          _playedToday ? 'Tekrar tamamlandı' : 'Oyuna başla',
                          style: TextStyle(
                            color: scheme.primary,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Icon(Icons.arrow_forward_rounded,
                            color: scheme.primary, size: 17),
                      ],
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

class _WordQueueSummary extends StatelessWidget {
  const _WordQueueSummary({
    required this.reviewCount,
    required this.todayStudiedWordCount,
    required this.onReviewTap,
    required this.onNewTap,
    required this.onAllTap,
  });

  final int? reviewCount;
  final int todayStudiedWordCount;
  final VoidCallback onReviewTap;
  final VoidCallback onNewTap;
  final VoidCallback onAllTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 10),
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
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.view_list_rounded,
                    color: scheme.primary, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bugünkü kelime sıran',
                      style: TextStyle(
                        color: context.appOnSurface,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'İhtiyacın olan listeyi seçip hemen çalış.',
                      style: TextStyle(
                        color: context.appOnSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _WordQueueTile(
                  count: reviewCount,
                  title: 'Tekrar bekleyen',
                  icon: Icons.replay_rounded,
                  color: AppTheme.coral,
                  onTap: onReviewTap,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _WordQueueTile(
                  count: todayStudiedWordCount,
                  title: 'Bugün çalıştığın',
                  icon: Icons.today_rounded,
                  color: Theme.of(context).colorScheme.primary,
                  onTap: onNewTap,
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onAllTap,
              icon: const Icon(Icons.menu_book_rounded, size: 16),
              label: const Text('Tüm sözlüğü aç'),
              style: TextButton.styleFrom(
                foregroundColor: scheme.primary,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WordQueueTile extends StatelessWidget {
  const _WordQueueTile({
    required this.count,
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final int? count;
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: .07),
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: color.withValues(alpha: .16)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 19, color: color),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      count?.toString() ?? '—',
                      style: TextStyle(
                        color: color,
                        fontSize: 19,
                        height: 1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.appOnSurface,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  size: 18, color: color.withValues(alpha: .8)),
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
    required this.todayStudiedWordCount,
    required this.streakCount,
    required this.goalCompletedToday,
    required this.studyDateKeys,
  });

  final int dailyGoal;
  final int todayStudiedWordCount;
  final int streakCount;
  final bool goalCompletedToday;
  final Set<String> studyDateKeys;

  @override
  Widget build(BuildContext context) {
    final progress = dailyGoal <= 0
        ? 0.0
        : (todayStudiedWordCount / dailyGoal).clamp(0.0, 1.0).toDouble();
    final today = DateTime.now();
    final weekStart =
        DateTime(today.year, today.month, today.day - today.weekday + 1);
    const weekdayLabels = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.appOutline),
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
                child: Icon(Icons.local_fire_department_rounded,
                    color: AppTheme.amber, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$streakCount günlük seri',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(
                      goalCompletedToday
                          ? 'Günlük hedefini tamamladın. Serin devam ediyor.'
                          : streakCount > 0
                              ? 'Hedefini tamamla, serin devam etsin.'
                              : 'Hedefini tamamlayarak yeni bir seri başlat.',
                      style: TextStyle(
                          color: context.appOnSurfaceVariant, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: List.generate(7, (index) {
              final date = weekStart.add(Duration(days: index));
              final dateKey = '${date.year.toString().padLeft(4, '0')}-'
                  '${date.month.toString().padLeft(2, '0')}-'
                  '${date.day.toString().padLeft(2, '0')}';
              final isToday = date.year == today.year &&
                  date.month == today.month &&
                  date.day == today.day;
              final isStudied = studyDateKeys.contains(dateKey);
              final color = isStudied ? AppTheme.teal : context.appOutline;
              return Expanded(
                child: Column(
                  children: [
                    Text(
                      weekdayLabels[index],
                      style: TextStyle(
                        color: isToday
                            ? Theme.of(context).colorScheme.primary
                            : context.appOnSurfaceVariant,
                        fontSize: 10,
                        fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: isStudied
                            ? color.withValues(alpha: 0.14)
                            : Colors.transparent,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isToday
                              ? Theme.of(context).colorScheme.primary
                              : color,
                          width: isToday ? 1.5 : 1,
                        ),
                      ),
                      child: Icon(
                        isStudied ? Icons.check_rounded : Icons.circle,
                        size: isStudied ? 16 : 5,
                        color: isStudied ? AppTheme.teal : context.appOutline,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Günlük çalışma hedefi',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
              Text('$todayStudiedWordCount / $dailyGoal',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: context.appSurfaceVariant,
              valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.teal),
              minHeight: 7,
            ),
          ),
        ],
      ),
    );
  }
}
