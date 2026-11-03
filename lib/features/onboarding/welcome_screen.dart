import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/router.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _pageController = PageController();
  int _page = 0;

  static const _slides = [
    _WelcomeSlideData(
      eyebrow: 'GÜN BOYU GÖZÜNÜN ÖNÜNDE',
      title: 'Bir kelime, her ekran açışında.',
      description:
          'Ana ekran widget’ında günün İngilizce kelimesini ve Türkçe anlamını gör. İstersen telaffuzunu dinle, yeni kelimeye geç.',
      visual: _WelcomeVisual.widget,
    ),
    _WelcomeSlideData(
      eyebrow: 'KISA VE AKTİF ÇALIŞMA',
      title: 'Hatırlamaya çalış, sonra cevabı gör.',
      description:
          'Kelime kartlarında önce kendini dene. Anlamı aç, telaffuzu dinle ve bildim mi diye işaretle.',
      visual: _WelcomeVisual.flashcard,
    ),
    _WelcomeSlideData(
      eyebrow: 'UNUTMADAN TEKRAR',
      title: 'Öğrendiğin kelimeler aklında kalsın.',
      description:
          'Zorlandığın kelimeler tekrar listene döner. Günlük hedefin ve ilerlemen tek yerde görünür.',
      visual: _WelcomeVisual.revision,
    ),
    _WelcomeSlideData(
      eyebrow: 'GERÇEK HAYATTA KULLAN',
      title: 'Kelimeleri diyalogların içinde öğren.',
      description:
          'Yeni kelimeleri günlük durumlardaki kısa diyaloglarda gör. Böylece yalnızca anlamını değil, nerede ve nasıl kullanıldığını da öğren.',
      visual: _WelcomeVisual.dialogue,
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _continueToAuth({required bool register}) async {
    if (!mounted) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('welcome_completed', true);
    ref.read(welcomeCompletedProvider.notifier).state = true;
    if (!mounted) return;
    context.go(register ? '/register?preview=true' : '/login');
  }

  void _next() {
    if (_page < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.auto_stories_rounded,
                            color: scheme.onPrimary, size: 21),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'WordUp Daily',
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth > 760;
                        return PageView.builder(
                          controller: _pageController,
                          itemCount: _slides.length,
                          onPageChanged: (page) => setState(() => _page = page),
                          itemBuilder: (context, index) {
                            final item = _slides[index];
                            if (wide) {
                              return Row(
                                children: [
                                  Expanded(
                                    flex: 11,
                                    child: _VisualPanel(
                                      visual: item.visual,
                                      key: ValueKey('visual-$index'),
                                    ),
                                  ),
                                  const SizedBox(width: 56),
                                  Expanded(
                                    flex: 9,
                                    child: _SlideCopy(
                                      data: item,
                                      key: ValueKey('copy-$index'),
                                    ),
                                  ),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                Expanded(
                                  flex: 11,
                                  child: _VisualPanel(
                                    visual: item.visual,
                                    key: ValueKey('visual-$index'),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                _SlideCopy(
                                  data: item,
                                  compact: true,
                                  key: ValueKey('copy-$index'),
                                ),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Row(
                        children: List.generate(
                          _slides.length,
                          (index) => AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            margin: const EdgeInsets.only(right: 6),
                            width: index == _page ? 24 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: index == _page
                                  ? scheme.primary
                                  : scheme.outlineVariant,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (_page < _slides.length - 1)
                        FilledButton.icon(
                          onPressed: _next,
                          icon: const Icon(Icons.arrow_forward_rounded),
                          label: const Text('Devam et'),
                        )
                      else
                        FilledButton.icon(
                          onPressed: () => _continueToAuth(register: true),
                          icon: const Icon(Icons.auto_awesome_rounded),
                          label: const Text('Haydi Başlayalım'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  TextButton(
                    onPressed: () => _continueToAuth(register: false),
                    child: const Text('Zaten hesabım var · Giriş yap'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _WelcomeVisual { widget, flashcard, revision, dialogue }

class _WelcomeSlideData {
  const _WelcomeSlideData({
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.visual,
  });

  final String eyebrow;
  final String title;
  final String description;
  final _WelcomeVisual visual;
}

class _SlideCopy extends StatelessWidget {
  const _SlideCopy({required this.data, this.compact = false, super.key});

  final _WelcomeSlideData data;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisAlignment:
          compact ? MainAxisAlignment.start : MainAxisAlignment.center,
      crossAxisAlignment:
          compact ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(
          data.eyebrow,
          textAlign: compact ? TextAlign.center : TextAlign.start,
          style: TextStyle(
            color: scheme.primary,
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          data.title,
          textAlign: compact ? TextAlign.center : TextAlign.start,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w800,
                height: 1.12,
              ),
        ),
        const SizedBox(height: 12),
        Text(
          data.description,
          textAlign: compact ? TextAlign.center : TextAlign.start,
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 15,
            height: 1.55,
          ),
        ),
      ],
    ).animate().fadeIn(duration: 350.ms).slideY(begin: .04, end: 0);
  }
}

class _VisualPanel extends StatelessWidget {
  const _VisualPanel({required this.visual, super.key});

  final _WelcomeVisual visual;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 500),
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(34),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              scheme.primary.withValues(alpha: .10),
              scheme.tertiary.withValues(alpha: .10),
              scheme.surfaceContainerLow,
            ],
          ),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          switchInCurve: Curves.easeOutBack,
          switchOutCurve: Curves.easeIn,
          child: switch (visual) {
            _WelcomeVisual.widget =>
              const _DailyWordWidgetPreview(key: ValueKey('widget')),
            _WelcomeVisual.flashcard =>
              const _FlashcardPreview(key: ValueKey('flashcard')),
            _WelcomeVisual.revision =>
              const _RevisionPreview(key: ValueKey('revision')),
            _WelcomeVisual.dialogue =>
              const _DialoguePreview(key: ValueKey('dialogue')),
          },
        ),
      ),
    );
  }
}

class _DialoguePreview extends StatelessWidget {
  const _DialoguePreview({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 370),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: scheme.outlineVariant),
          boxShadow: [
            BoxShadow(
              color: scheme.shadow.withValues(alpha: .10),
              blurRadius: 30,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.local_cafe_rounded,
                      color: scheme.primary, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('KAFEDE SİPARİŞ',
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            letterSpacing: .5,
                          )),
                      Text('Günlük bir durum · A1',
                          style: TextStyle(
                              color: scheme.onSurfaceVariant, fontSize: 11)),
                    ],
                  ),
                ),
                Icon(Icons.volume_up_rounded, color: scheme.tertiary),
              ],
            ),
            const SizedBox(height: 18),
            const _DialogueBubble(
                speaker: 'BARISTA', text: 'What would you like to order?'),
            const SizedBox(height: 9),
            const _DialogueBubble(
              speaker: 'YOU',
              text: 'I’d like a coffee, please.',
              isUser: true,
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: scheme.tertiary.withValues(alpha: .10),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lightbulb_outline_rounded,
                      color: scheme.tertiary, size: 19),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('would like',
                            style: TextStyle(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w900)),
                        const SizedBox(height: 3),
                        Text('kibarca istemek · “I’d like…”',
                            style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12,
                                height: 1.35)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ).animate().fadeIn(duration: 450.ms).slideY(begin: .04, end: 0),
    );
  }
}

class _DialogueBubble extends StatelessWidget {
  const _DialogueBubble({
    required this.speaker,
    required this.text,
    this.isUser = false,
  });

  final String speaker;
  final String text;
  final bool isUser;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 270),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: isUser ? scheme.primaryContainer : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(speaker,
                style: TextStyle(
                    color: isUser ? scheme.primary : scheme.tertiary,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .7)),
            const SizedBox(height: 3),
            Text(text,
                style: TextStyle(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

class _DailyWordWidgetPreview extends StatefulWidget {
  const _DailyWordWidgetPreview({super.key});

  @override
  State<_DailyWordWidgetPreview> createState() =>
      _DailyWordWidgetPreviewState();
}

class _DailyWordWidgetPreviewState extends State<_DailyWordWidgetPreview> {
  static const _words = [
    ('curious', 'meraklı', 'I’m curious about the new app.'),
    ('brave', 'cesur', 'She was brave enough to try.'),
    ('gentle', 'nazik', 'He gave a gentle answer.'),
  ];
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) setState(() => _index = (_index + 1) % _words.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final word = _words[_index];
    return Center(
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 8,
            right: 10,
            child: _FloatingTag(
              icon: Icons.volume_up_rounded,
              label: 'Dinle',
              color: scheme.tertiary,
            )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .moveY(begin: 0, end: -7, duration: 1400.ms),
          ),
          Positioned(
            bottom: 20,
            left: 0,
            child: _FloatingTag(
              icon: Icons.refresh_rounded,
              label: 'Yeni kelime',
              color: scheme.primary,
            )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .moveY(begin: 0, end: 6, duration: 1700.ms),
          ),
          Container(
            width: 310,
            height: 335,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: scheme.outlineVariant),
              boxShadow: [
                BoxShadow(
                  color: scheme.shadow.withValues(alpha: .12),
                  blurRadius: 34,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.auto_stories_rounded,
                        color: scheme.primary, size: 19),
                    const SizedBox(width: 7),
                    Text('WORDUP · BUGÜN',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: .8,
                        )),
                    const Spacer(),
                    Text('A2',
                        style: TextStyle(
                            color: scheme.primary,
                            fontWeight: FontWeight.w900)),
                  ],
                ),
                const Spacer(),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  child: Column(
                    key: ValueKey(word.$1),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(word.$1,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -.8,
                          )),
                      const SizedBox(height: 4),
                      Text(word.$2,
                          style: TextStyle(
                            color: scheme.primary,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          )),
                      const SizedBox(height: 14),
                      Text(word.$3,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 13,
                            height: 1.4,
                          )),
                    ],
                  )
                      .animate()
                      .fadeIn(duration: 300.ms)
                      .slideY(begin: .08, end: 0),
                ),
                const Spacer(),
                Row(
                  children: [
                    _CircleAction(
                        icon: Icons.volume_up_rounded, color: scheme.tertiary),
                    const Spacer(),
                    Text('Ana ekranında',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        )),
                    const SizedBox(width: 8),
                    Icon(Icons.phone_android_rounded,
                        color: scheme.primary, size: 18),
                  ],
                ),
              ],
            ),
          )
              .animate()
              .fadeIn(duration: 450.ms)
              .scale(begin: const Offset(.94, .94)),
        ],
      ),
    );
  }
}

class _FlashcardPreview extends StatelessWidget {
  const _FlashcardPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SizedBox(
        width: 330,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Text('GÜNÜN ÇALIŞMASI',
                    style: TextStyle(
                      color: scheme.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    )),
                const Spacer(),
                Text('3 / 10',
                    style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 13),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: scheme.outlineVariant),
                boxShadow: [
                  BoxShadow(
                      color: scheme.shadow.withValues(alpha: .10),
                      blurRadius: 28,
                      offset: const Offset(0, 14))
                ],
              ),
              child: Column(
                children: [
                  Icon(Icons.lightbulb_outline_rounded,
                      color: scheme.tertiary, size: 28),
                  const SizedBox(height: 16),
                  Text('notice',
                      style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 38,
                          fontWeight: FontWeight.w900)),
                  const SizedBox(height: 7),
                  Text('Bu kelimenin anlamını hatırlıyor musun?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: scheme.onSurfaceVariant, height: 1.4)),
                  const SizedBox(height: 25),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(15)),
                    child: Text('Anlamı göster',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: scheme.onPrimaryContainer,
                            fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ).animate().rotate(begin: -.018, end: 0, duration: 500.ms).fadeIn(),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                    child: _AnswerPill(
                        icon: Icons.close_rounded,
                        text: 'Bilemedim',
                        color: scheme.error)),
                const SizedBox(width: 10),
                Expanded(
                    child: _AnswerPill(
                        icon: Icons.check_rounded,
                        text: 'Bildim',
                        color: scheme.tertiary)),
              ],
            ).animate().fadeIn(delay: 180.ms).slideY(begin: .15, end: 0),
          ],
        ),
      ),
    );
  }
}

class _RevisionPreview extends StatelessWidget {
  const _RevisionPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 370),
        padding: const EdgeInsets.all(23),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: scheme.outlineVariant),
          boxShadow: [
            BoxShadow(
                color: scheme.shadow.withValues(alpha: .10),
                blurRadius: 30,
                offset: const Offset(0, 14))
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: scheme.tertiary.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(13)),
                  child: Icon(Icons.local_fire_department_rounded,
                      color: scheme.tertiary),
                ),
                const SizedBox(width: 11),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('Günlük ilerlemen',
                          style: TextStyle(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w800)),
                      Text('Küçük adımlar, kalıcı öğrenme',
                          style: TextStyle(
                              color: scheme.onSurfaceVariant, fontSize: 12)),
                    ])),
                Text('4 gün',
                    style: TextStyle(
                        color: scheme.primary, fontWeight: FontWeight.w900)),
              ],
            ),
            const SizedBox(height: 24),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Bugünkü hedef',
                  style: TextStyle(
                      color: scheme.onSurface, fontWeight: FontWeight.w800)),
              Text('7 / 10 kelime',
                  style: TextStyle(
                      color: scheme.primary, fontWeight: FontWeight.w900)),
            ]),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: .7),
                duration: const Duration(milliseconds: 1100),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 10,
                  backgroundColor: scheme.surfaceContainerHighest,
                  color: scheme.tertiary,
                ),
              ),
            ),
            const SizedBox(height: 22),
            const _RevisionWordRow(
                word: 'notice', meaning: 'fark etmek', due: 'Tekrar zamanı'),
            const SizedBox(height: 12),
            const _RevisionWordRow(
                word: 'gentle', meaning: 'nazik', due: 'Yarın'),
            const SizedBox(height: 12),
            const _RevisionWordRow(
                word: 'brave', meaning: 'cesur', due: '3 gün sonra'),
          ],
        ),
      ).animate().fadeIn(duration: 450.ms).slideY(begin: .04, end: 0),
    );
  }
}

class _RevisionWordRow extends StatelessWidget {
  const _RevisionWordRow(
      {required this.word, required this.meaning, required this.due});

  final String word;
  final String meaning;
  final String due;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(Icons.check_circle_rounded, color: scheme.tertiary, size: 19),
        const SizedBox(width: 9),
        Expanded(
            child: Text('$word · $meaning',
                style: TextStyle(
                    color: scheme.onSurface, fontWeight: FontWeight.w700))),
        Text(due,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11)),
      ],
    );
  }
}

class _FloatingTag extends StatelessWidget {
  const _FloatingTag(
      {required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
                color:
                    Theme.of(context).colorScheme.shadow.withValues(alpha: .12),
                blurRadius: 16,
                offset: const Offset(0, 6))
          ],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w800,
                  fontSize: 12)),
        ]),
      );
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
            color: color.withValues(alpha: .13), shape: BoxShape.circle),
        child: Icon(icon, color: color),
      );
}

class _AnswerPill extends StatelessWidget {
  const _AnswerPill(
      {required this.icon, required this.text, required this.color});
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
        decoration: BoxDecoration(
            color: color.withValues(alpha: .11),
            borderRadius: BorderRadius.circular(14)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 5),
          Text(text,
              style: TextStyle(
                  color: color, fontSize: 12, fontWeight: FontWeight.w800)),
        ]),
      );
}
