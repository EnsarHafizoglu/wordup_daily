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

/// End of a study session, designed like a quiet printed result card: a
/// serif verdict, one large figure, a hairline-ruled tally and a single gold
/// action. No emoji, no coloured boxes; everything fits on one screen.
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

  static const _months = [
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

  @override
  Widget build(BuildContext context) {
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

    final String verdict;
    final String line;
    if (pct == 100) {
      verdict = 'Kusursuz.';
      line = 'Hepsini ilk seferde bildin.';
    } else if (pct >= 80) {
      verdict = 'Çok iyi.';
      line = 'Birkaç kelime daha, sonra hepsi senin.';
    } else if (pct >= 50) {
      verdict = 'Güzel iş.';
      line = 'Zorlandıkların tekrar listende seni bekliyor.';
    } else {
      verdict = 'İyi bir başlangıç.';
      line = 'Yeni kelimeler ilk seferde zor gelir; tekrarlar yerine oturtur.';
    }

    final String nextNote;
    if (wrong > 0) {
      nextNote = '$wrong kelime tekrar listene eklendi.';
    } else if (onOpenDialogue != null) {
      nextNote = 'Kelimeler hazır. Şimdi onları diyalogda kullan.';
    } else {
      nextNote = 'Tekrar zamanları cevaplarına göre kaydedildi.';
    }

    // One primary action: the dialogue if it is open, otherwise the words
    // that need another pass, otherwise back home.
    final String primaryLabel;
    final IconData primaryIcon;
    final VoidCallback primaryAction;
    if (onOpenDialogue != null) {
      primaryLabel = dialogueActionLabel;
      primaryIcon = Icons.arrow_forward_rounded;
      primaryAction = onOpenDialogue!;
    } else if (wrong > 0) {
      primaryLabel = 'Zorlandığın $wrong kelimeyi çalış';
      primaryIcon = Icons.replay_rounded;
      primaryAction = () => onRetryFailed(failedWords);
    } else {
      primaryLabel = 'Ana sayfaya dön';
      primaryIcon = Icons.arrow_forward_rounded;
      primaryAction = onHome;
    }

    final now = DateTime.now();
    final date = '${now.day} ${_months[now.month - 1]}';
    final ink = context.appOnSurface;
    final soft = context.appOnSurfaceVariant;
    final gold = context.heroAccent;
    final rule = AppTheme.accent.withValues(alpha: .35);

    Widget fade(Widget child, int delayMs) => child
        .animate()
        .fadeIn(delay: delayMs.ms, duration: 420.ms, curve: Curves.easeOut)
        .slideY(begin: .06, end: 0, curve: Curves.easeOutCubic);

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(28, 18, 28, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Masthead
                          Row(children: [
                            Text('OTURUM SONU',
                                style: AppTheme.font(
                                    color: gold,
                                    fontSize: 10.5,
                                    letterSpacing: 2,
                                    fontWeight: FontWeight.w800)),
                            const SizedBox(width: 10),
                            Expanded(child: Container(height: 1, color: rule)),
                            const SizedBox(width: 10),
                            Text('$date · $level',
                                style: AppTheme.font(
                                    color: soft,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600)),
                          ]),
                          const Spacer(flex: 3),
                          fade(
                              Text(verdict,
                                  style: AppTheme.display(
                                      color: ink,
                                      fontSize: 40,
                                      height: 1.05,
                                      letterSpacing: -.6)),
                              0),
                          const SizedBox(height: 10),
                          fade(
                              Text(line,
                                  style: TextStyle(
                                      color: soft, fontSize: 15, height: 1.45)),
                              90),
                          const Spacer(flex: 2),
                          // The figure
                          fade(
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  TweenAnimationBuilder<double>(
                                    tween: Tween(begin: 0, end: correct * 1.0),
                                    duration: const Duration(milliseconds: 900),
                                    curve: Curves.easeOutCubic,
                                    builder: (context, v, _) => Text(
                                      '${v.round()}',
                                      style: AppTheme.display(
                                          color: ink,
                                          fontSize: 92,
                                          height: .9,
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(
                                        left: 6, bottom: 10),
                                    child: Text('/ $total',
                                        style: AppTheme.display(
                                            color: soft,
                                            fontSize: 28,
                                            fontWeight: FontWeight.w500)),
                                  ),
                                  const Spacer(),
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text('%$pct',
                                            style: AppTheme.font(
                                                color: gold,
                                                fontSize: 18,
                                                fontWeight: FontWeight.w800)),
                                        Text('ilk seferde',
                                            style: TextStyle(
                                                color: soft, fontSize: 11.5)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              180),
                          const SizedBox(height: 14),
                          // Gold progress hairline
                          fade(
                              ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: pct / 100),
                                  duration: const Duration(milliseconds: 900),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, v, _) =>
                                      LinearProgressIndicator(
                                    value: v,
                                    minHeight: 3,
                                    backgroundColor: context.heroTrack,
                                    valueColor:
                                        AlwaysStoppedAnimation<Color>(
                                            AppTheme.progress(
                                                context.isDarkMode)),
                                  ),
                                ),
                              ),
                              220),
                          const Spacer(flex: 2),
                          // Ruled tally
                          fade(
                              Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                decoration: BoxDecoration(
                                  border: Border.symmetric(
                                      horizontal: BorderSide(color: rule)),
                                ),
                                child: IntrinsicHeight(
                                  child: Row(children: [
                                    _Tally(value: '$total', label: 'kelime'),
                                    VerticalDivider(
                                        width: 1, thickness: 1, color: rule),
                                    _Tally(value: '$correct', label: 'bildin'),
                                    VerticalDivider(
                                        width: 1, thickness: 1, color: rule),
                                    _Tally(
                                        value: '$wrong',
                                        label: 'tekrara kaldı'),
                                  ]),
                                ),
                              ),
                              280),
                          if (failedWords.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            fade(
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final w in failedWords.take(6))
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          border: Border.all(color: rule),
                                        ),
                                        child: Text(w.word,
                                            style: TextStyle(
                                                color: ink,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600)),
                                      ),
                                    if (failedWords.length > 6)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 4, vertical: 6),
                                        child: Text(
                                            '+${failedWords.length - 6}',
                                            style: TextStyle(
                                                color: soft,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700)),
                                      ),
                                  ],
                                ),
                                320),
                          ],
                          const SizedBox(height: 14),
                          fade(
                              Text(nextNote,
                                  style: AppTheme.display(
                                          color: soft,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w500,
                                          letterSpacing: 0)
                                      .copyWith(fontStyle: FontStyle.italic)),
                              360),
                          const Spacer(flex: 3),
                          fade(
                              GoldButton(
                                label: primaryLabel,
                                icon: primaryIcon,
                                onPressed: primaryAction,
                              ),
                              420),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              TextButton(
                                onPressed: onRestart,
                                style:
                                    TextButton.styleFrom(foregroundColor: soft),
                                child: const Text('Baştan çalış'),
                              ),
                              Text('·', style: TextStyle(color: soft)),
                              if (onOpenDialogue != null && wrong > 0) ...[
                                TextButton(
                                  onPressed: () => onRetryFailed(failedWords),
                                  style: TextButton.styleFrom(
                                      foregroundColor: soft),
                                  child: const Text('Zorlananlar'),
                                ),
                                Text('·', style: TextStyle(color: soft)),
                              ],
                              TextButton(
                                onPressed: onHome,
                                style:
                                    TextButton.styleFrom(foregroundColor: soft),
                                child: const Text('Ana sayfa'),
                              ),
                            ],
                          ),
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

class _Tally extends StatelessWidget {
  const _Tally({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(value,
              style: AppTheme.display(
                  color: context.appOnSurface,
                  fontSize: 24,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(label,
              style: TextStyle(
                  color: context.appOnSurfaceVariant,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600)),
        ]),
      );
}

/// The session-end screen with sample data, for design previews only.
@visibleForTesting
Widget debugSessionCompletePreview({
  required List<VocabularyWord> words,
  Set<String> failedIds = const {},
  bool withDialogue = true,
}) =>
    _SessionCompleteScreen(
      session: _SessionState(
          queue: words, failedWordIds: failedIds, isComplete: true),
      level: 'B2',
      onRestart: () {},
      onRetryFailed: (_) {},
      onHome: () {},
      onOpenDialogue: withDialogue ? () {} : null,
    );
