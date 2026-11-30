import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/learning_unit.dart';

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
          message:
              'Bağlantını kontrol edip yeniden dene. Yol tabloları ve okuma izinleri Supabase’de hazır olmalı.',
          action: 'Yeniden dene',
          onPressed: () => ref.invalidate(learningPathProvider(level)),
        ),
        data: (snapshot) {
          if (snapshot.requiresSignIn) {
            return const _PathMessage(
              icon: Icons.lock_outline_rounded,
              title: 'Öğrenme yolu için giriş yap',
              message:
                  'Adımlar, hesabındaki kelime ve diyalog ilerlemesine göre açılır.',
            );
          }
          if (snapshot.isEmpty) {
            return const _PathMessage(
              icon: Icons.route_outlined,
              title: 'Öğrenme yolu henüz hazır değil',
              message:
                  'Bu seviye için öğrenme adımları henüz eklenmemiş. İçerikler eklendiğinde rotan burada görünecek.',
            );
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(learningPathProvider(level)),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 34),
                  children: [
                    _PathHero(level: level, steps: snapshot.steps),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Text('ÖĞRENME ROTASI',
                            style: TextStyle(
                                color: context.appOnSurfaceMuted,
                                fontSize: 10,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w900)),
                        const Spacer(),
                        Text('${snapshot.steps.length} durak',
                            style: TextStyle(
                                color: context.appOnSurfaceVariant,
                                fontSize: 11,
                                fontWeight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _LearningRoute(steps: snapshot.steps),
                    const SizedBox(height: 8),
                    Text('Her durağı tamamla, yeni yolların kilidini aç.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: context.appOnSurfaceMuted,
                            fontSize: 11,
                            height: 1.4)),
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

class _PathHero extends StatelessWidget {
  const _PathHero({required this.level, required this.steps});

  final String level;
  final List<LearningUnitStep> steps;

  @override
  Widget build(BuildContext context) {
    final completed = steps.where((step) => step.dialogueCompleted).length;
    final progress = steps.isEmpty ? 0.0 : completed / steps.length;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF275B4A), Color(0xFF193A35)]
              : const [Color(0xFF327960), Color(0xFF214E43)],
        ),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF22624D).withValues(alpha: .2),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -12,
            top: -15,
            child: Icon(Icons.route_rounded,
                size: 92, color: Colors.white.withValues(alpha: .06)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.explore_rounded,
                    size: 15, color: Color(0xFFE8C891)),
                const SizedBox(width: 7),
                Text('SEVİYE $level  ·  KELİME VE DİYALOG ROTASI',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: .78),
                        fontSize: 9,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w900)),
              ]),
              const SizedBox(height: 9),
              const Text('İngilizce yolculuğun',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      height: 1.08,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -.45)),
              const SizedBox(height: 6),
              Text('Kelimeleri öğren, diyalogları tamamla ve rotanda ilerle.',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: .77),
                      fontSize: 12,
                      height: 1.4)),
              const SizedBox(height: 16),
              Row(children: [
                _HeroPill(
                    icon: Icons.place_outlined,
                    label: '${steps.length} öğrenme durağı'),
                const SizedBox(width: 8),
                _HeroPill(
                    icon: Icons.check_circle_outline_rounded,
                    label: '$completed tamamlandı'),
              ]),
              const SizedBox(height: 15),
              Row(children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 7,
                      backgroundColor: Colors.white.withValues(alpha: .18),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFFFFBE68)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text('$completed / ${steps.length}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w900)),
              ]),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: .12)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: const Color(0xFFE8C891), size: 13),
          const SizedBox(width: 5),
          Text(label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w700)),
        ]),
      );
}

class _LearningRoute extends StatefulWidget {
  const _LearningRoute({required this.steps});

  final List<LearningUnitStep> steps;

  @override
  State<_LearningRoute> createState() => _LearningRouteState();
}

class _LearningRouteState extends State<_LearningRoute>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final completedEdges =
        widget.steps.takeWhile((step) => step.dialogueCompleted).length;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) => CustomPaint(
        painter: _LearningRoutePainter(
          nodeCount: widget.steps.length,
          nodeHeight: 118,
          completedEdges: completedEdges,
          progress: Curves.easeInOut.transform(_pulse.value),
          completedColor: const Color(0xFF63A981),
          pendingColor: context.appOutline.withValues(alpha: .8),
          activeColor: const Color(0xFFE8A94F),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var index = 0; index < widget.steps.length; index++)
              _LearningMapNode(
                step: widget.steps[index],
                index: index,
              ),
          ],
        ),
      ),
    );
  }
}

class _LearningMapNode extends StatelessWidget {
  const _LearningMapNode({required this.step, required this.index});

  final LearningUnitStep step;
  final int index;

  @override
  Widget build(BuildContext context) {
    final completed = step.dialogueCompleted;
    final active = !completed && (step.wordsUnlocked || step.dialogueUnlocked);
    final Color accent = !step.isReady
        ? Theme.of(context).colorScheme.error
        : completed
            ? const Color(0xFF4C9C70)
            : active
                ? const Color(0xFFD89A54)
                : context.appOnSurfaceMuted;
    final IconData icon = !step.isReady
        ? Icons.error_outline_rounded
        : completed
            ? Icons.check_rounded
            : active
                ? Icons.auto_awesome_rounded
                : Icons.lock_rounded;
    final title = step.titleTr.isNotEmpty
        ? step.titleTr
        : step.titleEn.isNotEmpty
            ? step.titleEn
            : 'Diyalog ${step.sequenceNo}';
    final status = !step.isReady
        ? 'İÇERİK HAZIRLANIYOR'
        : completed
            ? 'TAMAMLANDI'
            : step.dialogueUnlocked
                ? 'DİYALOG AÇILDI'
                : step.wordsUnlocked
                    ? 'KELİMELERİ ÖĞREN'
                    : 'KİLİTLİ · ÖNCEKİ DURAĞI TAMAMLA';
    final isLeft = index.isEven;

    return SizedBox(
      height: 118,
      child: LayoutBuilder(builder: (context, constraints) {
        final sideSpace = (constraints.maxWidth * .22 - 28).clamp(0.0, 76.0);
        final badge = _RouteBadge(
          icon: icon,
          accent: accent,
          active: active,
          completed: completed,
        );
        final card = _LearningStopCard(
          step: step,
          title: title,
          status: status,
          accent: accent,
          active: active,
          completed: completed,
        );
        return Row(
          children: isLeft
              ? [
                  SizedBox(width: sideSpace),
                  badge,
                  const SizedBox(width: 9),
                  Expanded(child: card),
                ]
              : [
                  Expanded(child: card),
                  const SizedBox(width: 9),
                  badge,
                  SizedBox(width: sideSpace),
                ],
        );
      }),
    );
  }
}

class _RouteBadge extends StatelessWidget {
  const _RouteBadge({
    required this.icon,
    required this.accent,
    required this.active,
    required this.completed,
  });

  final IconData icon;
  final Color accent;
  final bool active;
  final bool completed;

  @override
  Widget build(BuildContext context) => Container(
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: accent,
          border: Border.all(color: context.appBackground, width: 3),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: active ? .38 : .2),
              blurRadius: active ? 18 : 11,
              spreadRadius: active ? 2 : 0,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Icon(icon, color: Colors.white, size: completed ? 25 : 22),
      );
}

class _LearningStopCard extends StatelessWidget {
  const _LearningStopCard({
    required this.step,
    required this.title,
    required this.status,
    required this.accent,
    required this.active,
    required this.completed,
  });

  final LearningUnitStep step;
  final String title;
  final String status;
  final Color accent;
  final bool active;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
        decoration: BoxDecoration(
          color: context.appSurface,
          borderRadius: BorderRadius.circular(18),
          border:
              Border.all(color: accent.withValues(alpha: active ? .5 : .28)),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: active ? .12 : .06),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(children: [
              Icon(
                  completed
                      ? Icons.check_circle_rounded
                      : Icons.explore_rounded,
                  size: 11,
                  color: accent),
              const SizedBox(width: 5),
              Expanded(
                child: Text(status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: accent,
                        fontSize: 8,
                        letterSpacing: .55,
                        fontWeight: FontWeight.w900)),
              ),
              Text(step.sequenceNo.toString().padLeft(2, '0'),
                  style: TextStyle(
                      color: context.appOnSurfaceMuted,
                      fontSize: 9,
                      fontWeight: FontWeight.w900)),
            ]),
            const SizedBox(height: 3),
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: context.appOnSurface,
                    fontSize: 15,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.2)),
            const SizedBox(height: 3),
            Text('${step.wordIds.length} kelime · ${step.titleEn}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: context.appOnSurfaceVariant,
                    fontSize: 9,
                    fontWeight: FontWeight.w700)),
            if (step.canStudyWords || step.dialogueUnlocked) ...[
              const SizedBox(height: 6),
              Row(children: [
                if (step.canStudyWords)
                  Expanded(
                    child: SizedBox(
                      height: 30,
                      child: FilledButton.tonalIcon(
                        onPressed: () => context.push(
                            '/learn?unitId=${Uri.encodeComponent(step.id)}'),
                        icon: const Icon(Icons.school_rounded, size: 14),
                        label: Text(
                            'Kelimeler · ${step.unlearnedWordIds.length}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 9)),
                        style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 7)),
                      ),
                    ),
                  ),
                if (step.canStudyWords && step.dialogueUnlocked)
                  const SizedBox(width: 6),
                if (step.dialogueUnlocked)
                  Expanded(
                    child: SizedBox(
                      height: 30,
                      child: FilledButton.icon(
                        onPressed: () =>
                            context.push('/dialogues/${step.dialogueId}'),
                        icon: const Icon(Icons.chat_bubble_outline_rounded,
                            size: 13),
                        label: Text(completed ? 'Diyaloğu aç' : 'Diyaloğa geç',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 9)),
                        style: FilledButton.styleFrom(
                            backgroundColor: colorScheme.primary,
                            padding: const EdgeInsets.symmetric(horizontal: 6)),
                      ),
                    ),
                  ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

class _LearningRoutePainter extends CustomPainter {
  const _LearningRoutePainter({
    required this.nodeCount,
    required this.nodeHeight,
    required this.completedEdges,
    required this.progress,
    required this.completedColor,
    required this.pendingColor,
    required this.activeColor,
  });

  final int nodeCount;
  final double nodeHeight;
  final int completedEdges;
  final double progress;
  final Color completedColor;
  final Color pendingColor;
  final Color activeColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (nodeCount < 2) return;
    final activeEdge = completedEdges.clamp(0, nodeCount - 2);
    for (var index = 0; index < nodeCount - 1; index++) {
      final start = Offset(size.width * (index.isEven ? .22 : .78),
          nodeHeight * index + nodeHeight / 2);
      final end = Offset(size.width * (index.isEven ? .78 : .22),
          nodeHeight * (index + 1) + nodeHeight / 2);
      final middleY = (start.dy + end.dy) / 2;
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(start.dx, middleY, end.dx, middleY, end.dx, end.dy);
      final done = index < completedEdges;
      final color = done
          ? completedColor
          : index == activeEdge
              ? activeColor.withValues(alpha: .78)
              : pendingColor;
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = done || index == activeEdge ? 4 : 3
          ..strokeCap = StrokeCap.round,
      );
      if (!done && index != activeEdge) {
        final dotPaint = Paint()..color = pendingColor.withValues(alpha: .72);
        for (var dot = 1; dot <= 4; dot++) {
          final point = _pointOnCurve(start, end, middleY, dot / 5);
          canvas.drawCircle(point, 1.5, dotPaint);
        }
      }
      if (!done && index == activeEdge) {
        final point = _pointOnCurve(start, end, middleY, progress);
        canvas.drawCircle(
          point,
          5 + progress * 2,
          Paint()..color = activeColor.withValues(alpha: .18 + progress * .14),
        );
        canvas.drawCircle(point, 3, Paint()..color = activeColor);
      }
    }
  }

  Offset _pointOnCurve(Offset start, Offset end, double middleY, double t) {
    final inverse = 1 - t;
    final p1 = Offset(start.dx, middleY);
    final p2 = Offset(end.dx, middleY);
    return Offset(
      inverse * inverse * inverse * start.dx +
          3 * inverse * inverse * t * p1.dx +
          3 * inverse * t * t * p2.dx +
          t * t * t * end.dx,
      inverse * inverse * inverse * start.dy +
          3 * inverse * inverse * t * p1.dy +
          3 * inverse * t * t * p2.dy +
          t * t * t * end.dy,
    );
  }

  @override
  bool shouldRepaint(covariant _LearningRoutePainter oldDelegate) =>
      oldDelegate.nodeCount != nodeCount ||
      oldDelegate.nodeHeight != nodeHeight ||
      oldDelegate.completedEdges != completedEdges ||
      oldDelegate.progress != progress ||
      oldDelegate.completedColor != completedColor ||
      oldDelegate.pendingColor != pendingColor ||
      oldDelegate.activeColor != activeColor;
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
                  fontWeight: FontWeight.w900,
                )),
            const SizedBox(height: 7),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.appOnSurfaceVariant,
                  fontSize: 13,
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
