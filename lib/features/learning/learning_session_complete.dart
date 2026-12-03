// lib/features/learning/learning_session_complete.dart
part of 'learning_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Oturum Tamamlama Ekranı
// ─────────────────────────────────────────────────────────────────────────────

class _LearningUnitNotice extends StatelessWidget {
  const _LearningUnitNotice({
    required this.message,
    required this.onBack,
    this.dialogueId,
    this.onOpenDialogue,
  });

  final String message;
  final String? dialogueId;
  final VoidCallback onBack;
  final VoidCallback? onOpenDialogue;

  @override
  Widget build(BuildContext context) {
    final canOpenDialogue = dialogueId != null && onOpenDialogue != null;
    return Scaffold(
      backgroundColor: context.appBackground,
      appBar: AppBar(title: const Text('Öğrenme adımı')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                canOpenDialogue
                    ? Icons.chat_bubble_outline_rounded
                    : Icons.lock_outline_rounded,
                color: Theme.of(context).colorScheme.primary,
                size: 46,
              ),
              const SizedBox(height: 14),
              Text(message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.appOnSurface,
                    fontSize: 15,
                    height: 1.45,
                    fontWeight: FontWeight.w700,
                  )),
              const SizedBox(height: 18),
              if (canOpenDialogue)
                FilledButton.icon(
                  onPressed: onOpenDialogue,
                  icon: const Icon(Icons.chat_rounded),
                  label: const Text('Diyaloğu aç'),
                ),
              TextButton.icon(
                onPressed: onBack,
                icon: const Icon(Icons.route_rounded),
                label: const Text('Öğrenme yoluna dön'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionNextStep extends StatelessWidget {
  const _SessionNextStep({
    required this.missedCount,
    required this.hasDialogue,
  });

  final int missedCount;
  final bool hasDialogue;

  @override
  Widget build(BuildContext context) {
    final Color accent;
    final IconData icon;
    final String title;
    final String message;
    if (missedCount > 0) {
      accent = Theme.of(context).colorScheme.error;
      icon = Icons.refresh_rounded;
      title = 'Sıradaki: zorlandığın kelimeleri pekiştir';
      message = '$missedCount kelime tekrar listene eklendi.';
    } else if (hasDialogue) {
      accent = Theme.of(context).colorScheme.primary;
      icon = Icons.forum_outlined;
      title = 'Sıradaki: günün diyaloğu';
      message = 'Kelimeleri tamamladın. Şimdi öğrendiklerini diyalogda kullan.';
    } else {
      accent = AppTheme.accent;
      icon = Icons.event_repeat_rounded;
      title = 'Tekrar planın güncellendi';
      message =
          'Cevaplarına göre kelimelerin tekrar zamanı kaydedildi. Sıradaki çalışmanı ana ekrandan seçebilirsin.';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: accent.withValues(alpha: .24)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 19),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: context.appOnSurface,
                        fontSize: 12,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 3),
                Text(message,
                    style: TextStyle(
                        color: context.appOnSurfaceVariant,
                        fontSize: 11,
                        height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionCompleteScreen extends StatelessWidget {
  final _SessionState session;
  final String level;
  final VoidCallback onRestart;
  final ValueChanged<List<VocabularyWord>> onRetryFailed;
  final VoidCallback onHome;
  final VoidCallback? onOpenDialogue;
  final String dialogueActionLabel;

  const _SessionCompleteScreen({
    required this.session,
    required this.level,
    required this.onRestart,
    required this.onRetryFailed,
    required this.onHome,
    this.dialogueActionLabel = 'Diyaloğa geç',
    this.onOpenDialogue,
  });

  @override
  Widget build(BuildContext context) {
    // Bu oturumda en az bir kez takılınan benzersiz kelimeler
    final errorColor = Theme.of(context).colorScheme.error;
    final failedWords = session.queue
        .where((w) => session.failedWordIds.contains(w.id))
        .fold<Map<String, VocabularyWord>>({}, (map, w) {
          map[w.id] = w;
          return map;
        })
        .values
        .toList();

    final total = session.queue.map((w) => w.id).toSet().length;
    final wrong = failedWords.length;
    final correct = (total - wrong).clamp(0, total);
    final pct = total == 0 ? 0 : (correct / total * 100).round();

    String badge;
    String message;
    Color badgeColor;

    if (pct >= 80) {
      badge = '🏆';
      message = 'Muhteşem! Gerçekten iyi bir performans!';
      badgeColor = AppTheme.levelC2;
    } else if (pct >= 60) {
      badge = '⭐';
      message = 'Güzel iş! Düzenli çalışmayla daha da ilerlersin.';
      badgeColor = AppTheme.success;
    } else {
      badge = '💪';
      message = 'İyi bir başlangıç! Tekrar tekrar çalışmak seni güçlendirir.';
      badgeColor = AppTheme.accentDark;
    }

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Text(badge, style: TextStyle(fontSize: 64)).animate().scale(
                        begin: const Offset(0.3, 0.3),
                        end: const Offset(1, 1),
                        duration: 600.ms,
                        curve: Curves.elasticOut,
                      ),
                  const SizedBox(height: 16),
                  Text(
                    'Oturum Tamamlandı!',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                    textAlign: TextAlign.center,
                  ).animate().fadeIn(delay: 200.ms, duration: 400.ms),
                  const SizedBox(height: 6),
                  Text(
                    message,
                    style: TextStyle(
                      color: context.appOnSurfaceVariant,
                      fontSize: 14,
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ).animate().fadeIn(delay: 300.ms, duration: 400.ms),
                  const SizedBox(height: 24),

                  // Skor Kartları
                  Row(
                    children: [
                      _ScoreCard(
                        label: 'Toplam',
                        value: total,
                        emoji: '📚',
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      _ScoreCard(
                        label: 'İlk Seferde Doğru',
                        value: correct,
                        emoji: '✅',
                        color: AppTheme.success,
                      ),
                      const SizedBox(width: 10),
                      _ScoreCard(
                        label: 'Zorlanan',
                        value: wrong,
                        emoji: '❌',
                        color: AppTheme.error,
                      ),
                    ],
                  ).animate().fadeIn(delay: 400.ms, duration: 400.ms),
                  const SizedBox(height: 16),

                  // Başarı Yüzdesi
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border:
                          Border.all(color: badgeColor.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '$pct%',
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w900,
                            color: badgeColor,
                          ),
                        ),
                        Text(
                          'Başarı oranı',
                          style: TextStyle(
                            color: context.appOnSurfaceVariant,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: pct / 100,
                            backgroundColor: context.appSurfaceVariant,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(badgeColor),
                            minHeight: 6,
                          ),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(delay: 500.ms, duration: 400.ms),

                  const SizedBox(height: 14),
                  _SessionNextStep(
                    missedCount: wrong,
                    hasDialogue: onOpenDialogue != null,
                  ),

                  // Zorlanılan Kelimeler Listesi
                  if (failedWords.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: errorColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: errorColor.withValues(alpha: 0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.refresh_rounded,
                                  color: errorColor, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                'Zorlandığın Kelimeler (${failedWords.length})',
                                style: TextStyle(
                                  color: errorColor,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: failedWords.map((w) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: context.appSurfaceVariant,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: errorColor.withValues(alpha: 0.2)),
                                ),
                                child: Text(
                                  '${w.word} · ${w.meaningTr}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: context.appOnSurface,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => onRetryFailed(failedWords),
                              icon: Icon(Icons.bolt_rounded, size: 18),
                              label: Text(
                                  'Bilemediğim ${failedWords.length} Kelimeyi Tekrar Et'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: errorColor,
                                foregroundColor:
                                    Theme.of(context).colorScheme.onError,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(delay: 600.ms, duration: 400.ms),
                  ],

                  const SizedBox(height: 24),

                  // Butonlar
                  if (onOpenDialogue != null) ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: onOpenDialogue,
                        icon: const Icon(Icons.chat_bubble_outline_rounded),
                        label: Text(dialogueActionLabel),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: onRestart,
                      icon: Icon(Icons.replay_rounded, size: 18),
                      label: Text('Bu Seansı Baştan Çalış'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ).animate().fadeIn(delay: 700.ms, duration: 400.ms),

                  const SizedBox(height: 10),

                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: onHome,
                      icon: Icon(Icons.home_outlined, size: 18),
                      label: Text('Ana Menüye Dön'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ).animate().fadeIn(delay: 750.ms, duration: 400.ms),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  final String label;
  final int value;
  final String emoji;
  final Color color;

  const _ScoreCard({
    required this.label,
    required this.value,
    required this.emoji,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(emoji, style: TextStyle(fontSize: 22)),
            const SizedBox(height: 4),
            Text(
              '$value',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: context.appOnSurfaceVariant,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
