import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Ana eylem düğmesi.
///
/// Varsayılan altın degradedir. [brand] açıkken ana sayfadaki yeşil
/// (koyu temada nane) degrade kullanılır.
class GoldButton extends StatelessWidget {
  const GoldButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 54,
    this.expand = true,
    this.loading = false,
    this.brand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final bool expand;
  final bool loading;

  /// Ana sayfanın yeşil eylem rengi.
  final bool brand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final radius = BorderRadius.circular(AppTheme.radiusMd);
    final isDark = context.isDarkMode;
    final fg = brand
        ? AppTheme.onCta(isDark)
        : isDark
            ? const Color(0xFF1A1405)
            : AppTheme.onGold;
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
          )
        else ...[
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.font(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                letterSpacing: .2,
                color: fg,
              ),
            ),
          ),
          if (icon != null) ...[
            const SizedBox(width: 8),
            Icon(icon, size: 19, color: fg),
          ],
        ],
      ],
    );
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: enabled || loading ? 1 : .5,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors:
                brand ? AppTheme.ctaGradient(isDark) : AppTheme.goldGradient,
          ),
          boxShadow: !enabled
              ? const []
              : brand
                  ? AppTheme.ctaShadow(isDark)
                  : AppTheme.goldShadow,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: enabled ? onPressed : null,
            borderRadius: radius,
            splashColor: Colors.white.withValues(alpha: .25),
            highlightColor: Colors.white.withValues(alpha: .08),
            child: Container(
              height: height,
              padding: const EdgeInsets.symmetric(horizontal: 22),
              decoration: BoxDecoration(
                borderRadius: radius,
                // Üst kenarda ince bir parıltı.
                border: Border(
                  top: BorderSide(
                    color: Colors.white.withValues(alpha: brand ? .18 : .45),
                    width: .8,
                  ),
                ),
              ),
              alignment: Alignment.center,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

/// Küçük, büyük harfli vurgu etiketi ("BUGÜNÜN DURAĞI" gibi).
class GoldEyebrow extends StatelessWidget {
  const GoldEyebrow(this.text, {super.key, this.icon, this.color});

  final String text;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.heroAccent;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: c),
          const SizedBox(width: 6),
        ] else ...[
          Container(width: 14, height: 1.2, color: c),
          const SizedBox(width: 8),
        ],
        Text(
          text,
          style: AppTheme.font(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.6,
            color: c,
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Yükleme iskeletleri
// ─────────────────────────────────────────────────────────────────────────────

/// Altındaki iskelet kutularının üzerinden yumuşak bir ışık geçirir.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
    // Sonsuz değil: yükleme uzarsa ~15 sn sonra sakin, sabit iskelette durur
    // (pil ve testlerde pumpAndSettle için).
  )..repeat(count: 10);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: _ShimmerScope(notifier: _controller, child: widget.child),
      );
}

class _ShimmerScope extends InheritedNotifier<AnimationController> {
  const _ShimmerScope({required super.notifier, required super.child});

  static double? valueOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_ShimmerScope>()
      ?.notifier
      ?.value;
}

class _SlideGradient extends GradientTransform {
  const _SlideGradient(this.percent);
  final double percent;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * percent, 0, 0);
}

/// İskelet parçası: Shimmer içinde kullanılır.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 8,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final base = isDark ? const Color(0xFF2A2621) : const Color(0xFFEEEAE1);
    final shine = isDark ? const Color(0xFF39342D) : const Color(0xFFFAF8F3);
    final t = _ShimmerScope.valueOf(context);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: t == null ? base : null,
        gradient: t == null
            ? null
            : LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [base, shine, base],
                stops: const [0.3, 0.5, 0.7],
                transform: _SlideGradient(t * 2.4 - 1.2),
              ),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Liste ekranları için hazır iskelet: başlık kartı + satırlar.
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.itemCount = 6,
    this.padding = const EdgeInsets.fromLTRB(0, 4, 0, 24),
    this.showHero = false,
    this.itemHeight = 68,
  });

  final int itemCount;
  final EdgeInsetsGeometry padding;
  final bool showHero;
  final double itemHeight;

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        padding: padding,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          if (showHero) ...[
            const SkeletonBox(height: 190, radius: 28),
            const SizedBox(height: 18),
          ],
          for (var i = 0; i < itemCount; i++) ...[
            _SkeletonRow(height: itemHeight, wide: i.isEven),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow({required this.height, required this.wide});

  final double height;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd + 2),
        border: Border.all(color: context.appOutline.withValues(alpha: .6)),
      ),
      child: Row(
        children: [
          const SkeletonBox(width: 40, height: 40, radius: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FractionallySizedBox(
                  widthFactor: wide ? .55 : .4,
                  child: const SkeletonBox(height: 13),
                ),
                const SizedBox(height: 8),
                FractionallySizedBox(
                  widthFactor: wide ? .32 : .5,
                  child: const SkeletonBox(height: 9),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tam ekran yükleme iskeleti (detay ekranları için).
class SkeletonPage extends StatelessWidget {
  const SkeletonPage({super.key, this.showHero = true, this.itemCount = 5});

  final bool showHero;
  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: SkeletonList(
        showHero: showHero,
        itemCount: itemCount,
        padding: const EdgeInsets.only(top: 16, bottom: 24),
      ),
    );
  }
}
