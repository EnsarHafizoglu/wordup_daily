// lib/features/learning/learning_active_session.dart
part of 'learning_screen.dart';

// Active learning session

class _ActiveSessionScreen extends ConsumerStatefulWidget {
  final _SessionState session;
  final String level;
  final LearningMode mode;
  final bool answering;
  final VoidCallback onShowAnswer;
  final ValueChanged<WordAnswer> onAnswer;
  final VoidCallback onQuit;

  const _ActiveSessionScreen({
    required this.session,
    required this.level,
    required this.mode,
    required this.answering,
    required this.onShowAnswer,
    required this.onAnswer,
    required this.onQuit,
  });

  @override
  ConsumerState<_ActiveSessionScreen> createState() =>
      _ActiveSessionScreenState();
}

class _ActiveSessionScreenState extends ConsumerState<_ActiveSessionScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _flipController;
  late Animation<double> _flipAnimation;
  bool _isFront = true;
  // Sürükleme konumu yalnızca kartı yeniden çizer; tüm ekranı değil.
  final ValueNotifier<double> _drag = ValueNotifier<double>(0);
  double get _dragDx => _drag.value;
  set _dragDx(double value) => _drag.value = value;

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      duration: const Duration(milliseconds: 380),
      vsync: this,
    );
    _flipAnimation =
        Tween<double>(begin: 0, end: math.pi).animate(CurvedAnimation(
      parent: _flipController,
      curve: Curves.easeInOutCubic,
    ));
    if (widget.session.showAnswer) {
      _isFront = false;
      _flipController.value = 1;
    }
  }

  @override
  void didUpdateWidget(_ActiveSessionScreen old) {
    super.didUpdateWidget(old);
    // Yeni karta geçince kartı ve sürüklemeyi sıfırla
    if (old.session.currentIndex != widget.session.currentIndex) {
      _flipController.reset();
      _isFront = true;
      _dragDx = 0.0;
    }
    // Cevap gösterilince kart dönsün
    if (!old.session.showAnswer && widget.session.showAnswer && _isFront) {
      _flipFront();
    }
  }

  @override
  void dispose() {
    _flipController.dispose();
    _drag.dispose();
    super.dispose();
  }

  void _flipFront() {
    setState(() => _isFront = false);
    _flipController.forward();
  }

  void _flipBack() {
    setState(() => _isFront = true);
    _flipController.reverse();
  }

  void _handleTap() {
    if (widget.answering) return;
    if (_isFront) {
      _flipFront();
      if (!widget.session.showAnswer) {
        widget.onShowAnswer();
      }
    } else {
      _flipBack();
    }
  }

  void _finishSwipe(WordAnswer answer) {
    _dragDx = 0.0;
    if (widget.answering) return;
    widget.onAnswer(answer);
  }

  @override
  Widget build(BuildContext context) {
    final word = widget.session.current!;
    final color = _levelColor(word.level);
    final progress = widget.session.progress;
    final tts = ref.watch(_learningTtsProvider);
    final meta = _cefrMeta[word.level];
    final front = _FlashcardFront(
      word: word,
      color: color,
      meta: meta,
      tts: tts,
    );
    final back = Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()..rotateY(math.pi),
      child: _FlashcardBack(
        word: word,
        color: color,
        meta: meta,
        tts: tts,
      ),
    );

    return Scaffold(
      backgroundColor: context.appBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                // ── Top Bar ──────────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 5, 14, 0),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => _showQuitDialog(context),
                        icon: const Icon(Icons.close_rounded),
                        style: IconButton.styleFrom(
                          backgroundColor: context.appSurfaceVariant,
                          foregroundColor: context.appOnSurface,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  switch (widget.mode) {
                                    LearningMode.newWords => 'GÜNLÜK ÇALIŞMA',
                                    LearningMode.review => 'TEKRAR',
                                    LearningMode.mixed => 'KELİME ÇALIŞMASI',
                                  },
                                  style: TextStyle(
                                    color: context.appOnSurfaceMuted,
                                    fontSize: 9,
                                    letterSpacing: 1,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${widget.session.currentIndex + 1} / ${widget.session.queue.length}',
                                  style: TextStyle(
                                    color: context.appOnSurface,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: progress,
                                backgroundColor: context.appOutline,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  AppTheme.progress(context.isDarkMode),
                                ),
                                minHeight: 7,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(Icons.check_circle_rounded,
                                    size: 13, color: AppTheme.primary),
                                const SizedBox(width: 3),
                                Text(
                                  '${widget.session.correct}',
                                  style: const TextStyle(
                                    color: AppTheme.primaryDark,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Icon(Icons.refresh_rounded,
                                    size: 13, color: AppTheme.error),
                                const SizedBox(width: 3),
                                Text(
                                  '${widget.session.wrong}',
                                  style: const TextStyle(
                                    color: AppTheme.error,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Kart Alanı & Swipe ─────────────────────────────────────
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final cardHeight = math
                          .min(constraints.maxHeight * 0.72, 390.0)
                          .toDouble();
                      final cardWidth =
                          math.min(constraints.maxWidth - 40, 460.0).toDouble();
                      return Center(
                        child: SizedBox(
                          height: cardHeight,
                          width: cardWidth,
                          child: GestureDetector(
                            onTap: _handleTap,
                            onHorizontalDragStart: (_) {
                              _dragDx = 0;
                            },
                            onHorizontalDragUpdate: (details) {
                              if (widget.answering) return;
                              final maxDrag = cardWidth * 0.42;
                              _dragDx = (_dragDx + (details.primaryDelta ?? 0))
                                  .clamp(-maxDrag, maxDrag);
                            },
                            onHorizontalDragEnd: (details) {
                              if (widget.answering) return;
                              final threshold =
                                  math.max(64.0, cardWidth * 0.22);
                              final velocity = details.primaryVelocity ?? 0;
                              if (_dragDx > threshold ||
                                  (_dragDx > 24 && velocity > 700)) {
                                _finishSwipe(WordAnswer.remembered);
                              } else if (_dragDx < -threshold ||
                                  (_dragDx < -24 && velocity < -700)) {
                                _finishSwipe(WordAnswer.forgot);
                              } else {
                                _dragDx = 0.0;
                              }
                            },
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Transform.translate(
                                  offset: const Offset(7, 5),
                                  child: Transform.rotate(
                                    angle: .018,
                                    child: Container(
                                      width: cardWidth - 6,
                                      height: cardHeight - 4,
                                      decoration: BoxDecoration(
                                        color: context.appSurfaceVariant,
                                        borderRadius: BorderRadius.circular(29),
                                        border: Border.all(
                                          color: context.appOutline,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Transform.translate(
                                  offset: const Offset(-4, 2),
                                  child: Transform.rotate(
                                    angle: -.012,
                                    child: Container(
                                      width: cardWidth - 3,
                                      height: cardHeight - 2,
                                      decoration: BoxDecoration(
                                        color: Color.lerp(
                                            context.appSurface, color, .12)!,
                                        borderRadius: BorderRadius.circular(29),
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned.fill(
                                  child: ValueListenableBuilder<double>(
                                    valueListenable: _drag,
                                    builder: (context, dragDx, _) => Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Transform.translate(
                                          offset: Offset(dragDx, 0),
                                          child: Transform.rotate(
                                            angle: (dragDx / 900)
                                                .clamp(-0.22, 0.22),
                                            child: AnimatedBuilder(
                                              animation: _flipAnimation,
                                              builder: (context, child) {
                                                final angle =
                                                    _flipAnimation.value;
                                                final isFrontVisible =
                                                    angle < math.pi / 2;
                                                return Transform(
                                                  alignment: Alignment.center,
                                                  transform: Matrix4.identity()
                                                    ..setEntry(3, 2, 0.001)
                                                    ..rotateY(angle),
                                                  child: isFrontVisible
                                                      ? front
                                                      : back,
                                                );
                                              },
                                            ),
                                          ),
                                        ),
                                        // Overlay: Sağa kaydırırken BİLDİM rozeti
                                        if (dragDx > 25)
                                          Positioned(
                                            top: 24,
                                            right: 24,
                                            child: Opacity(
                                              opacity: ((dragDx - 25) / 50)
                                                  .clamp(0.0, 1.0),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 14,
                                                        vertical: 7),
                                                decoration: BoxDecoration(
                                                  color: AppTheme.success,
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: AppTheme.success
                                                          .withValues(
                                                              alpha: 0.35),
                                                      blurRadius: 10,
                                                    ),
                                                  ],
                                                ),
                                                child: const Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                        Icons
                                                            .check_circle_rounded,
                                                        color: Colors.white,
                                                        size: 16),
                                                    SizedBox(width: 5),
                                                    Text('BİLDİM',
                                                        style: TextStyle(
                                                            color: Colors.white,
                                                            fontWeight:
                                                                FontWeight.w900,
                                                            fontSize: 13)),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        // Overlay: Sola kaydırırken BİLEMEDİM rozeti
                                        if (dragDx < -25)
                                          Positioned(
                                            top: 24,
                                            left: 24,
                                            child: Opacity(
                                              opacity: ((-dragDx - 25) / 50)
                                                  .clamp(0.0, 1.0),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 14,
                                                        vertical: 7),
                                                decoration: BoxDecoration(
                                                  color: AppTheme.error,
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: AppTheme.error
                                                          .withValues(
                                                              alpha: 0.35),
                                                      blurRadius: 10,
                                                    ),
                                                  ],
                                                ),
                                                child: const Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(Icons.cancel_rounded,
                                                        color: Colors.white,
                                                        size: 16),
                                                    SizedBox(width: 5),
                                                    Text('BİLEMEDİM',
                                                        style: TextStyle(
                                                            color: Colors.white,
                                                            fontWeight:
                                                                FontWeight.w900,
                                                            fontSize: 13)),
                                                  ],
                                                ),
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
                      );
                    },
                  ),
                ),

                // ── Alt Butonlar ──────────────────────────────────────────
                if (!widget.session.showAnswer)
                  _ShowAnswerButton(onTap: _handleTap)
                else
                  const SizedBox(height: 16),
                LearningAnswerControls(
                  enabled: !widget.answering,
                  onForgot: () => widget.onAnswer(WordAnswer.forgot),
                  onRemembered: () => widget.onAnswer(WordAnswer.remembered),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showQuitDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Çalışmaya ara verilsin mi?'),
        content: Text(
          'Şimdiye kadar verdiğin cevaplar kaydedildi. Kalan kelimelere daha '
          'sonra tekrar başlayabilirsin.',
          style: TextStyle(color: context.appOnSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Çalışmaya devam et'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              widget.onQuit();
            },
            child:
                const Text('Ara ver', style: TextStyle(color: AppTheme.error)),
          ),
        ],
      ),
    );
  }
}
