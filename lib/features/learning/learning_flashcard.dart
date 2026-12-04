// lib/features/learning/learning_flashcard.dart
part of 'learning_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Flashcard Ön Yüzü
// ─────────────────────────────────────────────────────────────────────────────

class _FlashcardPalette {
  _FlashcardPalette(BuildContext context, Color levelColor)
      : surface = context.appSurface,
        border = context.appOutline,
        text = context.appOnSurface,
        secondary = context.appOnSurfaceVariant,
        exampleSurface = Theme.of(context).brightness == Brightness.dark
            ? Color.lerp(context.appSurface, context.appSurfaceVariant, .78)!
            : Colors.white.withValues(alpha: .72),
        accent = Theme.of(context).brightness == Brightness.dark
            ? HSLColor.fromColor(levelColor)
                .withLightness(.68)
                .withSaturation(.48)
                .toColor()
            : levelColor,
        // Kart başlığı: renkli blok yerine şampanya şerit + altın yazı.
        header = Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF2A2419)
            : const Color(0xFFF7EEDB),
        headerInk = context.heroAccent;

  final Color surface;
  final Color border;
  final Color text;
  final Color secondary;
  final Color exampleSurface;
  final Color accent;
  final Color header;
  final Color headerInk;
}

class _FlashcardFront extends StatelessWidget {
  final VocabularyWord word;
  final Color color;
  final dynamic meta;
  final FlutterTts tts;

  const _FlashcardFront({
    required this.word,
    required this.color,
    required this.meta,
    required this.tts,
  });

  @override
  Widget build(BuildContext context) {
    final palette = _FlashcardPalette(context, color);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: palette.border, width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6B5320).withValues(alpha: .10),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 13, 16, 13),
            decoration: BoxDecoration(
              color: palette.header,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              border: Border(
                  bottom: BorderSide(
                      color: AppTheme.accent.withValues(alpha: .25))),
            ),
            child: Row(children: [
              Icon(Icons.bookmark_rounded,
                  size: 16, color: palette.headerInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text('KELİME KARTI',
                    style: TextStyle(
                      color: palette.headerInk,
                      fontSize: 10,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w900,
                    )),
              ),
              Text('${word.level}  /  ${meta?.label ?? ''}',
                  style: TextStyle(
                    color: palette.headerInk,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  )),
            ]),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 14),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: math.max(0, constraints.maxHeight - 30),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: palette.accent.withValues(alpha: .12),
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: palette.accent.withValues(alpha: .28),
                              width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: palette.accent.withValues(alpha: .12),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Icon(Icons.auto_awesome_rounded,
                            color: palette.accent, size: 23),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        word.word,
                        style: TextStyle(
                          fontSize: 39,
                          height: 1.05,
                          fontWeight: FontWeight.w900,
                          color: palette.text,
                          letterSpacing: -1.5,
                        ),
                        textAlign: TextAlign.center,
                      ),

                      // Telaffuz
                      if (word.pronunciation?.isNotEmpty ?? false) ...[
                        const SizedBox(height: 8),
                        Text(
                          word.pronunciation!,
                          style: TextStyle(
                            color: palette.secondary,
                            fontSize: 16,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],

                      const SizedBox(height: 13),

                      // Konuşma türü
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: palette.accent.withValues(alpha: .1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          word.partOfSpeech,
                          style: TextStyle(
                            color: palette.accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),

                      const SizedBox(height: 13),

                      // TTS butonu
                      GestureDetector(
                        onTap: () => speakEnglish(tts, word.word),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 10),
                          decoration: BoxDecoration(
                            color: palette.accent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: palette.accent.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.volume_up_rounded,
                                  color: palette.accent, size: 18),
                              const SizedBox(width: 6),
                              Text(
                                'Seslendir',
                                style: TextStyle(
                                  color: palette.accent,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      Text(
                        'KELİMEYİ HATIRLA',
                        style: TextStyle(
                          color: palette.secondary,
                          fontSize: 9,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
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

// ─────────────────────────────────────────────────────────────────────────────
// Flashcard Arka Yüzü
// ─────────────────────────────────────────────────────────────────────────────

class _FlashcardBack extends StatelessWidget {
  final VocabularyWord word;
  final Color color;
  final dynamic meta;
  final FlutterTts tts;

  const _FlashcardBack({
    required this.word,
    required this.color,
    required this.meta,
    required this.tts,
  });

  @override
  Widget build(BuildContext context) {
    final palette = _FlashcardPalette(context, color);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: palette.border, width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6B5320).withValues(alpha: .10),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 13, 16, 13),
            decoration: BoxDecoration(
              color: palette.header,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              border: Border(
                  bottom: BorderSide(
                      color: AppTheme.accent.withValues(alpha: .25))),
            ),
            child: Row(children: [
              Icon(Icons.auto_awesome_rounded,
                  size: 16, color: palette.headerInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text('ANLAMI KEŞFET',
                    style: TextStyle(
                      color: palette.headerInk,
                      fontSize: 10,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w900,
                    )),
              ),
              Text('${word.level}  /  ${meta?.label ?? ''}',
                  style: TextStyle(
                    color: palette.headerInk,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  )),
            ]),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: math.max(0, constraints.maxHeight - 36),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Kelime (küçük)
                      Text(
                        word.word,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: palette.accent,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        word.meaningTr,
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          color: palette.text,
                        ),
                        textAlign: TextAlign.center,
                      ).animate().fadeIn(duration: 300.ms).scale(
                            begin: const Offset(0.85, 0.85),
                            end: const Offset(1, 1),
                          ),
                      const SizedBox(height: 16),

                      // Örnek cümle
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: palette.exampleSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: palette.accent.withValues(alpha: .24)),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Icon(Icons.format_quote_rounded,
                                    size: 14, color: palette.accent),
                                const SizedBox(width: 4),
                                Text(
                                  'Örnek',
                                  style: TextStyle(
                                    color: palette.accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                GestureDetector(
                                  onTap: () =>
                                      speakEnglish(tts, word.exampleEn),
                                  child: Icon(Icons.volume_up_rounded,
                                      size: 16, color: palette.accent),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              word.exampleEn,
                              style: TextStyle(
                                fontSize: 13,
                                color: palette.text,
                                fontStyle: FontStyle.italic,
                                height: 1.5,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              word.exampleTr,
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.secondary,
                                height: 1.4,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ).animate().fadeIn(delay: 150.ms, duration: 300.ms),

                      const SizedBox(height: 12),
                    ],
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

// ─────────────────────────────────────────────────────────────────────────────
// Show Answer / Answer Buttons
// ─────────────────────────────────────────────────────────────────────────────

class _ShowAnswerButton extends StatelessWidget {
  final VoidCallback onTap;
  const _ShowAnswerButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 5, 20, 0),
      child: SizedBox(
        width: double.infinity,
        height: 43,
        child: OutlinedButton.icon(
          onPressed: onTap,
          icon: const Icon(Icons.flip_rounded, size: 17),
          label: const Text('Kartı çevir · cevabı gör'),
          style: OutlinedButton.styleFrom(
            foregroundColor: context.appPrimaryDark,
            side: BorderSide(
                color: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: .45)),
            backgroundColor: Theme.of(context)
                .colorScheme
                .primaryContainer
                .withValues(alpha: .32),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            textStyle: AppTheme.font(
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
