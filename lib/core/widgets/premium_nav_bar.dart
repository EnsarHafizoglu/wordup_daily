// lib/core/widgets/premium_nav_bar.dart
import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class PremiumNavItem {
  const PremiumNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Ekranın altında yüzen, oval (hap biçimli) gezinme çubuğu.
///
/// Seçili sekmenin arkasında kayan bir oval vurgu vardır; çubuk hafif buzlu
/// cam zemin, ince altın kenar ve yumuşak gölgeyle durur.
class PremiumNavBar extends StatelessWidget {
  const PremiumNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<PremiumNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const double height = 70;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final navTheme = Theme.of(context).navigationBarTheme;
    final mutedColor =
        navTheme.iconTheme?.resolve({})?.color ?? context.appOnSurfaceMuted;
    // Logodaki siyah-altın uyumu: açık temada kömür siyahı hap üstünde altın
    // yazı, koyu temada altın hap üstünde koyu yazı.
    final pillColors = dark
        ? AppTheme.goldGradient
        : const [Color(0xFF3A342A), Color(0xFF16130E)];
    final pillGlow = dark ? AppTheme.accent : const Color(0xFF16130E);
    final onPill = dark ? AppTheme.onGold : const Color(0xFFE2C47F);

    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height / 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? .45 : .12),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: const Color(0xFFC9A452).withValues(alpha: dark ? .10 : .08),
            blurRadius: 18,
            spreadRadius: -4,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height / 2),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: dark
                    ? [
                        const Color(0xFF23211C).withValues(alpha: .94),
                        const Color(0xFF15140F).withValues(alpha: .94),
                      ]
                    : [
                        Colors.white.withValues(alpha: .96),
                        const Color(0xFFFBF8F1).withValues(alpha: .94),
                      ],
              ),
              border: Border.all(
                color: const Color(0xFFC9A452)
                    .withValues(alpha: dark ? .30 : .35),
                width: 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: LayoutBuilder(builder: (context, constraints) {
                final itemWidth = constraints.maxWidth / items.length;
                return Stack(
                  children: [
                    // Kayan oval vurgu
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 380),
                      curve: Curves.easeOutBack,
                      left: itemWidth * selectedIndex + 4,
                      top: 0,
                      bottom: 0,
                      width: itemWidth - 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(height),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: pillColors,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: pillGlow.withValues(alpha: dark ? .35 : .30),
                              blurRadius: 14,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < items.length; i++)
                          Expanded(
                            child: _NavButton(
                              item: items[i],
                              selected: i == selectedIndex,
                              selectedColor: onPill,
                              mutedColor: mutedColor,
                              onTap: () => onSelected(i),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.selectedColor,
    required this.mutedColor,
    required this.onTap,
  });

  final PremiumNavItem item;
  final bool selected;
  final Color selectedColor;
  final Color mutedColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? selectedColor : mutedColor;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: InkResponse(
        onTap: onTap,
        radius: 40,
        highlightShape: BoxShape.rectangle,
        containedInkWell: false,
        splashColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: selected ? 1.08 : 1,
              duration: const Duration(milliseconds: 250),
              child: Icon(selected ? item.selectedIcon : item.icon,
                  color: color, size: 23),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 250),
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                color: color,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
              child: Text(item.label,
                  maxLines: 1, overflow: TextOverflow.fade, softWrap: false),
            ),
          ],
        ),
      ),
    );
  }
}
