import 'package:flutter/material.dart';

/// WordUp Daily tasarım sistemi.
///
/// Aydınlık, ferah ve premium bir görünüm için tek kaynak: renkler,
/// degradeler, gölgeler ve köşe yarıçapları burada tanımlanır. Ekranlar
/// sabit renk yazmak yerine bu değerleri kullanmalıdır.
class AppTheme {
  AppTheme._();

  /// Uygulamaya gömülü marka yazı tipi (assets/fonts). Çalışma anında
  /// internetten indirilmediği için ilk açılışta metinler hemen doğru görünür.
  static const fontFamily = 'PlusJakartaSans';

  // ── Marka: kraliyet indigo ────────────────────────────────────────────
  static const Color primaryLight = Color(0xFFECEEFE);
  static const Color primary = Color(0xFF4F5BD5);
  static const Color primaryDark = Color(0xFF363FA8);
  static const Color violet = Color(0xFF7B5CE6);

  // ── Vurgu: sıcak altın ────────────────────────────────────────────────
  static const Color accentLight = Color(0xFFFFF4DE);
  static const Color accent = Color(0xFFF5A524);
  static const Color accentDark = Color(0xFFB9740A);
  static const Color amberLight = accentLight;
  static const Color amber = accent;
  static const Color amberDark = accentDark;

  // ── Mercan ────────────────────────────────────────────────────────────
  static const Color coralLight = Color(0xFFFDECEA);
  static const Color coral = Color(0xFFEF6B5F);
  static const Color coralDark = Color(0xFFC34A3F);

  // ── Zümrüt (başarı) ───────────────────────────────────────────────────
  static const Color tealLight = Color(0xFFE2F6EE);
  static const Color teal = Color(0xFF12A57A);
  static const Color tealDark = Color(0xFF0B7A59);

  // ── Açık yüzeyler ve metin ────────────────────────────────────────────
  static const Color bgLight = Color(0xFFF6F7FB);
  static const Color bgCardLight = Color(0xFFFFFFFF);
  static const Color bgSurfaceLight = Color(0xFFEFF1F8);
  static const Color border = Color(0xFFE6E8F1);
  static const Color textPrimaryLight = Color(0xFF161A2E);
  static const Color textSecondaryLight = Color(0xFF535A75);
  static const Color textMutedLight = Color(0xFF8A90A8);
  static const Color error = Color(0xFFE5484D);
  static const Color success = teal;
  static const Color warning = accent;

  // ── Seviye renkleri ───────────────────────────────────────────────────
  static const Color levelA1 = Color(0xFF12A57A);
  static const Color levelA2 = Color(0xFF0E9FB5);
  static const Color levelB1 = Color(0xFF4F5BD5);
  static const Color levelB2 = Color(0xFF7B5CE6);
  static const Color levelC1 = Color(0xFFE08A1E);
  static const Color levelC2 = Color(0xFFE5484D);

  // ── Koyu yüzeyler ve metin ────────────────────────────────────────────
  static const Color bgDark = Color(0xFF0F1220);
  static const Color bgCard = Color(0xFF181C2E);
  static const Color bgSurface = Color(0xFF22273C);
  static const Color borderDarkMode = Color(0xFF2E3450);
  static const Color primaryOnDark = Color(0xFF9AA3FF);
  static const Color textPrimary = Color(0xFFEEF0FA);
  static const Color textSecondary = Color(0xFFB4B9D2);
  static const Color textMuted = Color(0xFF8288A6);

  // ── Degradeler ────────────────────────────────────────────────────────
  /// Öne çıkan kartlar (günün planı, öğrenme yolu, diyalog başlığı).
  static const List<Color> heroGradientLight = [
    Color(0xFF5865E6),
    Color(0xFF7B5CE6),
  ];
  static const List<Color> heroGradientDark = [
    Color(0xFF353E9E),
    Color(0xFF4A3796),
  ];

  /// Seri / ateş vurgusu.
  static const List<Color> streakGradient = [
    Color(0xFFFFC15A),
    Color(0xFFF5862A),
  ];

  /// Hero kartlarının üstündeki altın vurgu.
  static const Color heroHighlight = Color(0xFFFFD27A);

  /// Hero kartlarındaki ilerleme çubukları için yumuşak zümrüt.
  static const Color heroSuccess = Color(0xFF7BE3B8);

  static List<Color> heroGradient(bool isDark) =>
      isDark ? heroGradientDark : heroGradientLight;

  static LinearGradient heroLinearGradient(bool isDark) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: heroGradient(isDark),
      );

  // ── Gölgeler ve yarıçaplar ────────────────────────────────────────────
  static const double radiusSm = 12;
  static const double radiusMd = 16;
  static const double radiusLg = 22;

  /// Kartlar için yumuşak, katmanlı gölge.
  static List<BoxShadow> softShadow(bool isDark) => isDark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x0A1B2150),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
          BoxShadow(
            color: Color(0x0F1B2150),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ];

  /// Hero kartları için renkli gölge.
  static List<BoxShadow> heroShadow(bool isDark) => [
        BoxShadow(
          color: primary.withValues(alpha: isDark ? .18 : .28),
          blurRadius: 28,
          offset: const Offset(0, 14),
        ),
      ];

  /// Marka yazı tipiyle metin stili (ButtonStyle.textStyle gibi tema
  /// yazı tipini devralmayan yerler için).
  static TextStyle font({
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
    Color? color,
  }) =>
      TextStyle(
        fontFamily: fontFamily,
        fontSize: fontSize,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
        height: height,
        color: color,
      );

  static TextTheme _textTheme(TextTheme base, Color strong, Color soft) {
    final t = base
        .apply(fontFamily: fontFamily)
        .apply(bodyColor: strong, displayColor: strong);
    return t.copyWith(
      displayLarge: t.displayLarge?.copyWith(
          fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1.0),
      displayMedium: t.displayMedium?.copyWith(
          fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -.8),
      displaySmall: t.displaySmall?.copyWith(
          fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -.6),
      headlineLarge: t.headlineLarge?.copyWith(
          fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -.6),
      headlineMedium: t.headlineMedium?.copyWith(
          fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -.5),
      headlineSmall: t.headlineSmall?.copyWith(
          fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -.4),
      titleLarge: t.titleLarge?.copyWith(
          fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -.3),
      titleMedium: t.titleMedium?.copyWith(
          fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -.2),
      titleSmall:
          t.titleSmall?.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
      bodyLarge: t.bodyLarge?.copyWith(fontSize: 16, height: 1.5),
      bodyMedium:
          t.bodyMedium?.copyWith(fontSize: 14, height: 1.5, color: soft),
      bodySmall: t.bodySmall?.copyWith(fontSize: 12, color: soft),
      labelLarge: t.labelLarge?.copyWith(
          fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: .1),
      labelMedium: t.labelMedium?.copyWith(fontWeight: FontWeight.w600),
    );
  }

  static ThemeData _build({
    required Brightness brightness,
    required ColorScheme scheme,
    required Color background,
    required Color strongText,
    required Color softText,
    required Color mutedText,
    required Color outline,
    required Color inputFill,
    required Color navIndicator,
    required Color snackBg,
  }) {
    final isDark = brightness == Brightness.dark;
    final base = isDark
        ? ThemeData.dark(useMaterial3: true)
        : ThemeData.light(useMaterial3: true);
    final textTheme = _textTheme(base.textTheme, strongText, softText);
    final buttonText = TextStyle(
        fontFamily: fontFamily,
        fontWeight: FontWeight.w700,
        fontSize: 15,
        letterSpacing: .1);
    final buttonShape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd));

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      textTheme: textTheme,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: strongText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: -.4,
          color: strongText,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 0 : 1.5,
        shadowColor: const Color(0x331B2150),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: isDark ? BorderSide(color: outline) : BorderSide.none,
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: scheme.primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: scheme.error, width: 1.8),
        ),
        hintStyle: TextStyle(fontFamily: fontFamily, color: mutedText),
        labelStyle: TextStyle(fontFamily: fontFamily, color: softText),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          side: BorderSide(color: outline, width: 1.4),
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: buttonText,
          shape: buttonShape,
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: inputFill,
        side: BorderSide(color: outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(40)),
        labelStyle: TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w600,
            color: strongText),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusLg + 4)),
        titleTextStyle: textTheme.titleLarge,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerLow,
        linearMinHeight: 6,
        borderRadius: BorderRadius.circular(8),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? Colors.white : null),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? scheme.primary : null),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 0 : 3,
        shadowColor: const Color(0x261B2150),
        height: 70,
        indicatorColor: navIndicator,
        indicatorShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd)),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontFamily: fontFamily,
              fontSize: 12,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w800
                  : FontWeight.w600,
              color: states.contains(WidgetState.selected)
                  ? scheme.primary
                  : mutedText,
            )),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? scheme.primary
                  : mutedText,
              size: 24,
            )),
      ),
      dividerTheme: DividerThemeData(color: outline, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: snackBg,
        contentTextStyle: TextStyle(
            fontFamily: fontFamily,
            color: Colors.white,
            fontWeight: FontWeight.w600),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd)),
      ),
    );
  }

  static ThemeData get lightTheme {
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.light,
    ).copyWith(
      primary: primary,
      onPrimary: Colors.white,
      primaryContainer: primaryLight,
      onPrimaryContainer: primaryDark,
      secondary: accent,
      onSecondary: const Color(0xFF3A2600),
      secondaryContainer: accentLight,
      onSecondaryContainer: accentDark,
      tertiary: teal,
      onTertiary: Colors.white,
      tertiaryContainer: tealLight,
      onTertiaryContainer: tealDark,
      surface: bgCardLight,
      surfaceContainerLowest: bgCardLight,
      surfaceContainerLow: bgSurfaceLight,
      surfaceContainer: bgSurfaceLight,
      surfaceContainerHigh: const Color(0xFFE8EBF4),
      onSurface: textPrimaryLight,
      onSurfaceVariant: textSecondaryLight,
      outline: const Color(0xFFCDD1DF),
      outlineVariant: border,
      surfaceTint: Colors.transparent,
      error: error,
      onError: Colors.white,
    );

    return _build(
      brightness: Brightness.light,
      scheme: scheme,
      background: bgLight,
      strongText: textPrimaryLight,
      softText: textSecondaryLight,
      mutedText: textMutedLight,
      outline: border,
      inputFill: bgCardLight,
      navIndicator: primaryLight,
      snackBg: textPrimaryLight,
    );
  }

  static ThemeData get darkTheme {
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.dark,
    ).copyWith(
      primary: primaryOnDark,
      onPrimary: const Color(0xFF141A55),
      primaryContainer: const Color(0xFF2C3480),
      onPrimaryContainer: const Color(0xFFE1E4FF),
      secondary: const Color(0xFFFFC35C),
      onSecondary: const Color(0xFF3A2600),
      secondaryContainer: const Color(0xFF4A3510),
      onSecondaryContainer: const Color(0xFFFFE2B0),
      tertiary: const Color(0xFF5FD3A6),
      onTertiary: const Color(0xFF00382A),
      surface: bgCard,
      surfaceContainerLowest: bgDark,
      surfaceContainerLow: bgSurface,
      surfaceContainer: bgSurface,
      surfaceContainerHigh: const Color(0xFF2A3048),
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      outline: const Color(0xFF3B4262),
      outlineVariant: borderDarkMode,
      surfaceTint: Colors.transparent,
      error: const Color(0xFFFF8A8E),
      onError: const Color(0xFF4A0A0D),
    );

    return _build(
      brightness: Brightness.dark,
      scheme: scheme,
      background: bgDark,
      strongText: textPrimary,
      softText: textSecondary,
      mutedText: textMuted,
      outline: borderDarkMode,
      inputFill: bgSurface,
      navIndicator: const Color(0xFF2C3480),
      snackBg: bgSurface,
    );
  }
}

extension AppThemeColorRoles on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
  Color get appPrimaryDark => isDarkMode
      ? Theme.of(this).colorScheme.primaryContainer
      : AppTheme.primaryDark;
  Color get appBackground => Theme.of(this).scaffoldBackgroundColor;
  Color get appSurface => Theme.of(this).colorScheme.surface;
  Color get appSurfaceVariant => Theme.of(this).colorScheme.surfaceContainerLow;
  Color get appOutline => Theme.of(this).colorScheme.outlineVariant;
  Color get appOnSurface => Theme.of(this).colorScheme.onSurface;
  Color get appOnSurfaceVariant => Theme.of(this).colorScheme.onSurfaceVariant;
  Color get appOnSurfaceMuted =>
      Theme.of(this).colorScheme.onSurfaceVariant.withValues(alpha: .72);

  /// Öne çıkan kartların degradesi.
  LinearGradient get appHeroGradient => AppTheme.heroLinearGradient(isDarkMode);

  /// Kartlar için yumuşak gölge (koyu temada yok).
  List<BoxShadow> get appCardShadow => AppTheme.softShadow(isDarkMode);
}

/// Yumuşak gölgeli, dokunulabilir premium yüzey kartı.
class AppSurfaceCard extends StatelessWidget {
  const AppSurfaceCard({
    super.key,
    required this.child,
    this.onTap,
    this.radius = AppTheme.radiusLg,
    this.color,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: context.appCardShadow,
      ),
      child: Material(
        color: color ?? context.appSurface,
        shape: RoundedRectangleBorder(
          borderRadius: borderRadius,
          side: context.isDarkMode
              ? BorderSide(color: context.appOutline)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? child
            : InkWell(onTap: onTap, borderRadius: borderRadius, child: child),
      ),
    );
  }
}
