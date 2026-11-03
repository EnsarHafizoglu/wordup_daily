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
                  'Bu seviye için learning_units ve learning_unit_words içerikleri henüz eklenmemiş. Eşleme yapıldığında adımlar burada görünecek.',
            );
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(learningPathProvider(level)),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
              children: [
                _PathIntro(level: level, count: snapshot.steps.length),
                const SizedBox(height: 16),
                for (var index = 0; index < snapshot.steps.length; index++)
                  _LearningUnitCard(
                    step: snapshot.steps[index],
                    pathIndex: index + 1,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PathIntro extends StatelessWidget {
  const _PathIntro({required this.level, required this.count});

  final String level;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF24493D), Color(0xFF376B58)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          const Icon(Icons.route_rounded, color: Color(0xFFFFD27D), size: 30),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$level öğrenme yolu',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                    )),
                const SizedBox(height: 4),
                Text(
                  '$count adım · Kelimelerden sonra diyaloglar açılır',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .8),
                    fontSize: 12,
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

class _LearningUnitCard extends StatelessWidget {
  const _LearningUnitCard({required this.step, required this.pathIndex});

  final LearningUnitStep step;
  final int pathIndex;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final title = step.titleTr.isNotEmpty
        ? step.titleTr
        : (step.titleEn.isNotEmpty
            ? step.titleEn
            : 'Diyalog ${step.sequenceNo}');
    final learned = step.learnedWordIds.length;
    final total = step.wordIds.length;
    final Color accent;
    final IconData icon;
    final String state;
    if (!step.isReady) {
      accent = colorScheme.error;
      icon = Icons.error_outline_rounded;
      state = total == 0
          ? 'Bu adıma henüz kelime eşlemesi eklenmemiş'
          : 'Bu adıma bağlı aktif diyalog bulunamadı';
    } else if (step.dialogueCompleted) {
      accent = AppTheme.success;
      icon = Icons.check_circle_rounded;
      state = 'Adım tamamlandı';
    } else if (step.dialogueUnlocked) {
      accent = colorScheme.primary;
      icon = Icons.auto_awesome_rounded;
      state = 'Diyalog açıldı';
    } else if (step.wordsUnlocked) {
      accent = const Color(0xFFD89A54);
      icon = Icons.menu_book_rounded;
      state = '$learned / $total kelime öğrenildi';
    } else {
      accent = context.appOnSurfaceMuted;
      icon = Icons.lock_outline_rounded;
      state = 'Önceki adımdaki diyaloğu tamamla';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: accent.withValues(alpha: .28)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, color: accent, size: 20),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$pathIndex. adım · ${step.levelCode}',
                          style: TextStyle(
                            color: context.appOnSurfaceMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .3,
                          )),
                      const SizedBox(height: 3),
                      Text(title,
                          style: TextStyle(
                            color: context.appOnSurface,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          )),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(state,
                style: TextStyle(
                  color: accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                )),
            if (step.isReady) ...[
              const SizedBox(height: 4),
              Text('$total kelime · ${step.titleEn}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.appOnSurfaceVariant,
                    fontSize: 11,
                  )),
            ],
            if (step.canStudyWords || step.dialogueUnlocked) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  if (step.canStudyWords)
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => context.push(
                          '/learn?unitId=${Uri.encodeComponent(step.id)}',
                        ),
                        icon: const Icon(Icons.school_rounded, size: 17),
                        label: Text(
                            'Kelimeleri çalış · ${step.unlearnedWordIds.length}'),
                      ),
                    ),
                  if (step.canStudyWords && step.dialogueUnlocked)
                    const SizedBox(width: 8),
                  if (step.dialogueUnlocked)
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () =>
                            context.push('/dialogues/${step.dialogueId}'),
                        icon: const Icon(Icons.chat_bubble_outline_rounded,
                            size: 17),
                        label: Text(step.dialogueCompleted
                            ? 'Diyaloğu yeniden aç'
                            : 'Diyaloğu aç'),
                        style: FilledButton.styleFrom(
                          backgroundColor: colorScheme.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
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
