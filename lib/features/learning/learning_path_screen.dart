import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/learning_unit.dart';
import 'unit_word_chips.dart';

/// Where a stop on the path stands, from the learner's point of view.
enum _StopState { done, dialogueReady, wordsNeeded, locked, notReady }

_StopState _stateOf(LearningUnitStep step) {
  if (step.dialogueCompleted) return _StopState.done;
  if (!step.isReady) return _StopState.notReady;
  if (step.dialogueUnlocked) return _StopState.dialogueReady;
  if (step.canStudyWords) return _StopState.wordsNeeded;
  return _StopState.locked;
}

void _openStep(BuildContext context, LearningUnitStep step) {
  switch (_stateOf(step)) {
    case _StopState.done:
    case _StopState.dialogueReady:
      context.push('/dialogues/${Uri.encodeComponent(step.dialogueId)}');
    case _StopState.wordsNeeded:
      context.push('/learn?unitId=${Uri.encodeComponent(step.id)}');
    case _StopState.locked:
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text(
              'Bu durak kilitli. Önce “Şimdi sırada” kartındaki adımı tamamla.'),
        ));
    case _StopState.notReady:
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text('Bu durağın içeriği henüz hazırlanıyor.'),
        ));
  }
}

class LearningPathScreen extends ConsumerWidget {
  const LearningPathScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final level = ref.watch(userProfileProvider).valueOrNull?.level ?? 'A1';
    final path = ref.watch(learningPathProvider(level));

    return Scaffold(
      backgroundColor: context.appBackground,
      appBar: AppBar(title: const Text('Öğrenme yolu')),
      body: path.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => _PathMessage(
          icon: Icons.cloud_off_rounded,
          title: 'Öğrenme yolu yüklenemedi',
          message: 'İnternet bağlantını kontrol edip yeniden dene.',
          action: 'Yeniden dene',
          onPressed: () => ref.invalidate(learningPathProvider(level)),
        ),
        data: (snapshot) {
          if (snapshot.requiresSignIn) {
            return const _PathMessage(
              icon: Icons.lock_outline_rounded,
              title: 'Öğrenme yolu için giriş yap',
              message:
                  'Duraklar, hesabındaki kelime ve diyalog ilerlemesine göre açılır.',
            );
          }
          if (snapshot.isEmpty) {
            return const _PathMessage(
              icon: Icons.route_outlined,
              title: 'Bu seviye henüz hazır değil',
              message:
                  'Bu seviyenin diyalogları eklendiğinde rotan burada görünecek.',
            );
          }

          final steps = snapshot.steps;
          final current = snapshot.currentStep;
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(learningPathProvider(level)),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                      sliver: SliverList.list(children: [
                        LearningPathHero(
                          level: level,
                          completed: snapshot.completedCount,
                          total: steps.length,
                        ),
                        const SizedBox(height: 18),
                        const _SectionLabel('ŞİMDİ SIRADA'),
                        const SizedBox(height: 8),
                        if (current == null)
                          const LearningPathDoneCard()
                        else
                          LearningPathCurrentCard(step: current),
                        const SizedBox(height: 24),
                        Row(children: [
                          const _SectionLabel('TÜM DURAKLAR'),
                          const Spacer(),
                          Text(
                              '${snapshot.completedCount} / ${steps.length} tamamlandı',
                              style: TextStyle(
                                  color: context.appOnSurfaceVariant,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700)),
                        ]),
                        const SizedBox(height: 10),
                      ]),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
                      sliver: SliverList.builder(
                        itemCount: steps.length,
                        itemBuilder: (context, index) {
                          final step = steps[index];
                          final row = LearningPathStopRow(
                            step: step,
                            number: step.sequenceNo,
                            isCurrent: step.id == current?.id,
                            isFirst: index == 0,
                            isLast: index == steps.length - 1,
                          );
                          final newLevel = index == 0 ||
                              steps[index - 1].levelCode != step.levelCode;
                          if (!newLevel) return row;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(
                                    top: index == 0 ? 0 : 14, bottom: 6),
                                child:
                                    _SectionLabel('${step.levelCode} SEVİYESİ'),
                              ),
                              row,
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(
          color: context.appOnSurfaceMuted,
          fontSize: 11,
          letterSpacing: 1.1,
          fontWeight: FontWeight.w800));
}

class LearningPathHero extends StatelessWidget {
  const LearningPathHero({
    super.key,
    required this.level,
    required this.completed,
    required this.total,
  });

  final String level;
  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? 0.0 : completed / total;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        gradient: context.appHeroGradient,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.heroShadow(context.isDarkMode),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$level SEVİYESİNDEN BAŞLAYAN YOL',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: .8),
                  fontSize: 11,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('Öğrenme yolun',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.4)),
          const SizedBox(height: 14),
          // The loop every stop follows, so the learner knows the rules.
          const Row(children: [
            Expanded(
                child: _LoopStep(
                    icon: Icons.school_rounded, label: 'Kelimeleri\nöğren')),
            _LoopArrow(),
            Expanded(
                child: _LoopStep(
                    icon: Icons.forum_rounded, label: 'Diyaloğu\noyna')),
            _LoopArrow(),
            Expanded(
                child: _LoopStep(
                    icon: Icons.lock_open_rounded,
                    label: 'Sonraki\ndurak açılır')),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: Colors.white.withValues(alpha: .2),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                      AppTheme.heroHighlight),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text('$completed / $total',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800)),
          ]),
        ],
      ),
    );
  }
}

class _LoopStep extends StatelessWidget {
  const _LoopStep({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Column(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: .15),
          ),
          child: Icon(icon, size: 18, color: AppTheme.heroHighlight),
        ),
        const SizedBox(height: 6),
        Text(label,
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                height: 1.25,
                fontWeight: FontWeight.w700)),
      ]);
}

class _LoopArrow extends StatelessWidget {
  const _LoopArrow();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 22),
        child: Icon(Icons.arrow_forward_rounded,
            size: 16, color: Colors.white.withValues(alpha: .6)),
      );
}

class LearningPathCurrentCard extends StatelessWidget {
  const LearningPathCurrentCard({super.key, required this.step});

  final LearningUnitStep step;

  @override
  Widget build(BuildContext context) {
    final state = _stateOf(step);
    final primary = Theme.of(context).colorScheme.primary;
    final wordsLeft = step.unlearnedWordIds.length;
    final known = step.wordIds.length - wordsLeft;
    final (String task, String button, IconData icon) = switch (state) {
      _StopState.wordsNeeded => (
          known > 0
              ? 'Bu diyalogda geçen ${step.wordIds.length} kelimenin $known '
                  'tanesini zaten biliyorsun. Kalan $wordsLeft kelimeyi '
                  'öğrenince diyalog hemen açılır.'
              : 'Bu diyalogda geçen şu $wordsLeft kelimeyi öğren. '
                  'Öğrenince diyalog hemen açılır.',
          'Kelimeleri öğren ($wordsLeft)',
          Icons.school_rounded,
        ),
      _ => (
          'Kelimeleri öğrendin, diyalog hazır. Konuşmayı dinle ve '
              'önemli cümleleri sesli tekrar et.',
          'Diyaloğu başlat',
          Icons.play_arrow_rounded,
        ),
    };
    final learned = step.learnedWordIds.length;
    final total = step.wordIds.length;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(
            color: AppTheme.accent.withValues(alpha: .6), width: 1.5),
        boxShadow: AppTheme.softShadow(context.isDarkMode),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.accent.withValues(alpha: .16),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text('${step.levelCode} · DURAK ${step.sequenceNo}',
                  style: const TextStyle(
                      color: AppTheme.accentDark,
                      fontSize: 11,
                      letterSpacing: .6,
                      fontWeight: FontWeight.w800)),
            ),
            if (step.category.isNotEmpty) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Text(step.category,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: context.appOnSurfaceMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ]),
          const SizedBox(height: 10),
          Text(step.displayTitle,
              style: TextStyle(
                  color: context.appOnSurface,
                  fontSize: 21,
                  height: 1.15,
                  fontWeight: FontWeight.w800)),
          if (step.titleTr.isNotEmpty && step.titleEn.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(step.titleEn,
                style: TextStyle(
                    color: context.appOnSurfaceVariant, fontSize: 14)),
          ],
          const SizedBox(height: 12),
          Text(task,
              style: TextStyle(
                  color: context.appOnSurfaceVariant,
                  fontSize: 14,
                  height: 1.45)),
          if (state == _StopState.wordsNeeded) ...[
            const SizedBox(height: 12),
            UnitWordChips(
              wordIds: step.wordIds,
              learnedIds: step.learnedWordIds,
            ),
          ],
          if (total > 0) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: learned / total,
                    minHeight: 6,
                    backgroundColor: context.appOutline,
                    valueColor: AlwaysStoppedAnimation<Color>(primary),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text('$learned / $total kelime',
                  style: TextStyle(
                      color: context.appOnSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
            ]),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed: () => _openStep(context, step),
              icon: Icon(icon),
              label: Text(button),
              style: FilledButton.styleFrom(
                textStyle: const TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 16,
                    fontWeight: FontWeight.w800),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class LearningPathDoneCard extends StatelessWidget {
  const LearningPathDoneCard({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.teal.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        ),
        child: Row(children: [
          const Icon(Icons.emoji_events_rounded,
              color: AppTheme.accent, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Tüm durakları tamamladın! İstediğin diyaloğu öğrenme yolundan '
              'tekrar oynayabilirsin.',
              style: TextStyle(
                  color: context.appOnSurface,
                  fontSize: 14,
                  height: 1.4,
                  fontWeight: FontWeight.w600),
            ),
          ),
        ]),
      );
}

class LearningPathStopRow extends StatelessWidget {
  const LearningPathStopRow({
    super.key,
    required this.step,
    required this.number,
    required this.isCurrent,
    required this.isFirst,
    required this.isLast,
  });

  final LearningUnitStep step;
  final int number;
  final bool isCurrent;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final state = _stateOf(step);
    final primary = Theme.of(context).colorScheme.primary;
    final locked = state == _StopState.locked || state == _StopState.notReady;
    final Color nodeColor = switch (state) {
      _StopState.done => AppTheme.teal,
      _ when isCurrent => AppTheme.accent,
      _StopState.dialogueReady || _StopState.wordsNeeded => primary,
      _ => context.appOutline,
    };
    final String status = switch (state) {
      _StopState.done => 'Tamamlandı · tekrar oynayabilirsin',
      _StopState.dialogueReady => 'Diyalog hazır',
      _StopState.wordsNeeded =>
        '${step.unlearnedWordIds.length} kelime öğrenmen gerekiyor',
      _StopState.locked => 'Kilitli',
      _StopState.notReady => 'İçerik hazırlanıyor',
    };
    final lineColor = context.appOutline;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 40,
            child: Column(children: [
              Expanded(
                child: Container(
                    width: 2, color: isFirst ? Colors.transparent : lineColor),
              ),
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: locked ? context.appSurface : nodeColor,
                  border: Border.all(
                      color: locked ? lineColor : nodeColor, width: 2),
                ),
                child: switch (state) {
                  _StopState.done => const Icon(Icons.check_rounded,
                      size: 18, color: Colors.white),
                  _StopState.locked || _StopState.notReady => Icon(
                      Icons.lock_rounded,
                      size: 15,
                      color: context.appOnSurfaceMuted),
                  _ => Text('$number',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800)),
                },
              ),
              Expanded(
                child: Container(
                    width: 2, color: isLast ? Colors.transparent : lineColor),
              ),
            ]),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Opacity(
                opacity: locked ? .6 : 1,
                child: Material(
                  color: context.appSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: isCurrent
                          ? AppTheme.accent.withValues(alpha: .7)
                          : context.appOutline,
                      width: isCurrent ? 1.5 : 1,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _openStep(context, step),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                      child: Row(children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(step.displayTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: context.appOnSurface,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(height: 3),
                              Text(status,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: state == _StopState.done
                                          ? AppTheme.tealDark
                                          : context.appOnSurfaceVariant,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                        Icon(
                          locked
                              ? Icons.lock_outline_rounded
                              : Icons.chevron_right_rounded,
                          color: context.appOnSurfaceMuted,
                          size: locked ? 18 : 22,
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PathMessage extends StatelessWidget {
  const _PathMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.onPressed,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: context.appOnSurfaceMuted, size: 48),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.appOnSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                )),
            const SizedBox(height: 7),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.appOnSurfaceVariant,
                  fontSize: 14,
                  height: 1.45,
                )),
            if (action != null && onPressed != null) ...[
              const SizedBox(height: 16),
              FilledButton.tonal(onPressed: onPressed, child: Text(action!)),
            ],
          ],
        ),
      ),
    );
  }
}
