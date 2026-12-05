// lib/features/splash/intro_splash.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/wordrive_logo.dart';

/// Uygulama açılışındaki siyah-altın tanıtım ekranı.
///
/// Sistem açılış ekranındaki logoyla başlar; logo parlayarak büyür, "Wordrive"
/// yazısı ve slogan belirir, sonra ekran yavaşça kaybolup altta hazırlanan
/// uygulamayı gösterir.
class IntroSplash extends StatefulWidget {
  const IntroSplash({super.key, required this.child});

  /// Tanıtımın altında hazırlanan uygulama.
  final Widget child;

  static const duration = Duration(milliseconds: 3200);

  @override
  State<IntroSplash> createState() => _IntroSplashState();
}

class _IntroSplashState extends State<IntroSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: IntroSplash.duration)
        ..forward().whenComplete(() {
          if (mounted) setState(() => _done = true);
        });
  bool _done = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _seg(double t, double a, double b,
          [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (!_done)
          AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              final exit = _seg(t, .78, 1, Curves.easeInOutCubic);
              return IgnorePointer(
                ignoring: t > .85,
                child: Opacity(
                  opacity: 1 - exit,
                  child: Transform.scale(
                    scale: 1 + exit * .08,
                    child: _IntroFrame(t: t, seg: _seg),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _IntroFrame extends StatelessWidget {
  const _IntroFrame({required this.t, required this.seg});

  final double t;
  final double Function(double t, double a, double b, [Curve curve]) seg;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final logoIn = seg(t, 0, .32, Curves.easeOutBack);
    final glow = seg(t, .05, .45);
    final title = seg(t, .24, .5);
    final shine = seg(t, .34, .7, Curves.easeInOut);
    final tagline = seg(t, .42, .62);
    final bar = seg(t, .45, .8, Curves.easeInOut);
    final logoSize = math.min(size.width * .42, 190.0);

    return Material(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Altın ışık hâlesi
          Center(
            child: Container(
              width: size.width * (1.0 + glow * .5),
              height: size.width * (1.0 + glow * .5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  const Color(0xFFC9A452).withValues(alpha: .28 * glow),
                  const Color(0xFF8E6C2B).withValues(alpha: .10 * glow),
                  Colors.transparent,
                ], stops: const [
                  0,
                  .45,
                  1
                ]),
              ),
            ),
          ),
          // Yükselen altın tozlar
          CustomPaint(painter: _SparklePainter(progress: t, opacity: glow)),
          SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 5),
                Opacity(
                  opacity: seg(t, 0, .14, Curves.easeOut),
                  child: Transform.scale(
                    scale: .86 + .14 * logoIn,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(logoSize * .22),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFE2C47F)
                                .withValues(alpha: .35 * glow),
                            blurRadius: 60 * glow,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: WordriveLogo(size: logoSize),
                    ),
                  ),
                ),
                SizedBox(height: 30 + 8 * (1 - title)),
                Opacity(
                  opacity: title,
                  child: Transform.translate(
                    offset: Offset(0, 14 * (1 - title)),
                    child: ShaderMask(
                      blendMode: BlendMode.srcIn,
                      shaderCallback: (rect) {
                        final x = -1.0 + 3.0 * shine;
                        return LinearGradient(
                          begin: Alignment(x - 1, -.3),
                          end: Alignment(x + 1, .3),
                          colors: const [
                            Color(0xFFB08A3E),
                            Color(0xFFE2C47F),
                            Color(0xFFFFF4D6),
                            Color(0xFFE2C47F),
                            Color(0xFFB08A3E),
                          ],
                          stops: const [0, .35, .5, .65, 1],
                        ).createShader(rect);
                      },
                      child: Text(
                        'Wordrive',
                        style: AppTheme.display(
                          fontSize: 44,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .5,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Opacity(
                  opacity: tagline,
                  child: Transform.translate(
                    offset: Offset(0, 10 * (1 - tagline)),
                    child: Text(
                      'HER GÜN BİR KELİME, HER GÜN BİR ADIM',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: const Color(0xFFE2C47F).withValues(alpha: .8),
                        fontSize: 11.5,
                        letterSpacing: 2.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const Spacer(flex: 4),
                // İnce altın yükleme çizgisi
                Opacity(
                  opacity: tagline,
                  child: Container(
                    width: 120,
                    height: 3,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .08),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: bar,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(2),
                          gradient: const LinearGradient(
                              colors: AppTheme.goldGradient),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  const Color(0xFFE2C47F).withValues(alpha: .6),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 48),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SparklePainter extends CustomPainter {
  _SparklePainter({required this.progress, required this.opacity});

  final double progress;
  final double opacity;

  static final _seeds = List.generate(26, (i) {
    final r = math.Random(i * 7919 + 13);
    return (r.nextDouble(), r.nextDouble(), r.nextDouble(), r.nextDouble());
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    for (final (x, y, s, phase) in _seeds) {
      final rise = (y - progress * (.18 + .2 * s)) % 1.0;
      final twinkle = .5 + .5 * math.sin((progress * 6 + phase) * math.pi * 2);
      final paint = Paint()
        ..color = const Color(0xFFE2C47F)
            .withValues(alpha: (.25 + .55 * twinkle) * opacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6);
      canvas.drawCircle(
        Offset(x * size.width, rise * size.height),
        1.2 + 2.2 * s,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) =>
      old.progress != progress || old.opacity != opacity;
}
