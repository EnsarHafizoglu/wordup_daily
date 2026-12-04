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

  /// Başlıklar için zarif serif yazı tipi (Playfair Display).
  static const displayFontFamily = 'PlayfairDisplay';

  // ── Mürekkep (metin ve az kullanılan koyu vurgu) ─────────────────────
  // Siyah artık büyük yüzeylerde değil; yalnızca metinde ve ince detaylarda.
  static const Color primaryLight = Color(0xFFF6EEDC);
  static const Color primary = Color(0xFF9C7A36);
  static const Color primaryDark = Color(0xFF1E1A15);
  static const Color ink = Color(0xFF1E1A15);

  // ── Altın ─────────────────────────────────────────────────────────────
  static const Color accentLight = Color(0xFFF7EFDC);
  static const Color accent = Color(0xFFC9A452);
  static const Color accentDark = Color(0xFF8E6C2B);
  static const Color amberLight = accentLight;
  static const Color amber = accent;
  static const Color amberDark = accentDark;

  /// Parlak altın degrade (ana düğmeler, rozetler, seri).
  static const List<Color> goldGradient = [
    Color(0xFFE2C47F),
    Color(0xFFC9A452),
    Color(0xFFB08A3E),
  ];

  /// Altın düğmelerin üzerindeki metin rengi.
  static const Color onGold = Color(0xFF2A2010);

  // ── Mercan ────────────────────────────────────────────────────────────
  static const Color coralLight = Color(0xFFFBEDE8);
  static const Color coral = Color(0xFFC9694F);
  static const Color coralDark = Color(0xFFB2503F);

  // ── Zümrüt (başarı) ───────────────────────────────────────────────────
  static const Color tealLight = Color(0xFFE6F1EA);
  static const Color teal = Color(0xFF3B8A68);
  static const Color tealDark = Color(0xFF256B4E);

  // ── Açık yüzeyler ve metin (fildişi) ──────────────────────────────────
  static const Color bgLight = Color(0xFFFAF7F1);
  static const Color bgCardLight = Color(0xFFFFFFFF);
  static const Color bgSurfaceLight = Color(0xFFF4EFE5);
  static const Color border = Color(0xFFEDE5D5);
  static const Color textPrimaryLight = Color(0xFF1E1A15);
  static const Color textSecondaryLight = Color(0xFF625B50);
  static const Color textMutedLight = Color(0xFF9A9183);
  static const Color error = Color(0xFFC0473F);
  static const Color success = teal;
  static const Color warning = accent;

  // ── Seviye renkleri (altın tonlu, sakin) ──────────────────────────────
  static const Color levelA1 = Color(0xFF3B8A68);
  static const Color levelA2 = Color(0xFF3A7D86);
  static const Color levelB1 = Color(0xFFB08A3A);
  static const Color levelB2 = Color(0xFF8E6C3C);
  static const Color levelC1 = Color(0xFFB8733A);
  static const Color levelC2 = Color(0xFFA54F45);

  // ── Koyu yüzeyler ve metin (sıcak kömür, saf siyah değil) ─────────────
  static const Color bgDark = Color(0xFF141310);
  static const Color bgCard = Color(0xFF1D1B17);
  static const Color bgSurface = Color(0xFF26231E);
  static const Color borderDarkMode = Color(0xFF33302A);
  static const Color primaryOnDark = Color(0xFFD8B872);
  static const Color textPrimary = Color(0xFFF5F1E8);
  static const Color textSecondary = Color(0xFFC2BCAF);
  static const Color textMuted = Color(0xFF8F897E);

  // ── Öne çıkan (hero) kartlar ──────────────────────────────────────────
  /// Açık temada şampanya: siyah blok yerine sıcak fildişi + altın.
  static const List<Color> heroGradientLight = [
    Color(0xFFFFFCF6),
    Color(0xFFF8EEDA),
    Color(0xFFF1E2C2),
  ];
  static const List<Color> heroGradientDark = [
    Color(0xFF231F18),
    Color(0xFF2C261B),
  ];

  /// Seri / ateş vurgusu.
  static const List<Color> streakGradient = [
    Color(0xFFE6C676),
    Color(0xFFB8893A),
  ];

  /// Hero kartlarının üstündeki altın vurgu.
  static const Color heroHighlight = Color(0xFFB8913F);

  /// Hero kartlarındaki ilerleme çubukları için altın.
  static const Color heroSuccess = Color(0xFFC9A452);

  static List<Color> heroGradient(bool isDark) =>
      isDark ? heroGradientDark : heroGradientLight;

  static LinearGradient heroLinearGradient(bool isDark) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: heroGradient(isDark),
      );

  /// Hero kartının altın kılcal çerçevesi.
  static Border heroBorder(bool isDark) => Border.all(
        color: (isDark ? primaryOnDark : accent)
            .withValues(alpha: isDark ? .28 : .42),
        width: 1,
      );

  static Color heroForeground(bool isDark) => isDark ? textPrimary : ink;
  static Color heroForegroundSoft(bool isDark) =>
      isDark ? textSecondary : const Color(0xFF5E5547);
  static Color heroTrack(bool isDark) =>
      isDark ? Colors.white.withValues(alpha: .12) : const Color(0xFFE9DCBD);
  static Color heroAccent(bool isDark) => isDark ? primaryOnDark : accentDark;

  // ── Gölgeler ve yarıçaplar ────────────────────────────────────────────
  static const double radiusSm = 12;
  static const double radiusMd = 16;
  static const double radiusLg = 22;

  /// Kartlar için yumuşak, sıcak tonlu katmanlı gölge.
  static List<BoxShadow> softShadow(bool isDark) => isDark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x0A3B2C10),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
          BoxShadow(
            color: Color(0x0F3B2C10),
            blurRadius: 22,
            offset: Offset(0, 8),
          ),
        ];

  /// Hero kartları için altın tonlu, yayvan gölge.
  static List<BoxShadow> heroShadow(bool isDark) => isDark
      ? [
          BoxShadow(
            color: Colors.black.withValues(alpha: .35),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x14A07A2E),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
          BoxShadow(
            color: Color(0x24A07A2E),
            blurRadius: 34,
            offset: Offset(0, 14),
          ),
        ];

  /// Altın düğme gölgesi.
  static const List<BoxShadow> goldShadow = [
    BoxShadow(
      color: Color(0x40B08A3E),
      blurRadius: 18,
      offset: Offset(0, 7),
    ),
  ];

  /// Serif başlık stili (ekranların kendi başlıkları için).
  static TextStyle display({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w700,
    double? letterSpacing,
    double? height,
    Color? color,
  }) =>
      TextStyle(
        fontFamily: displayFontFamily,
        fontSize: fontSize,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing ?? -.2,
        height: height,
        color: color,
        // Playfair's default old-style figures look uneven in scores.
        fontFeatures: const [FontFeature.liningFigures()],
      );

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
      // Başlıklar serif (Playfair Display): dergi gibi zarif bir hiyerarşi.
      displayLarge: t.displayLarge?.copyWith(
          fontFamily: displayFontFamily,
          fontSize: 36,
          fontWeight: FontWeight.w700,
          letterSpacing: -.6),
      displayMedium: t.displayMedium?.copyWith(
          fontFamily: displayFontFamily,
          fontSize: 30,
          fontWeight: FontWeight.w700,
          letterSpacing: -.5),
      displaySmall: t.displaySmall?.copyWith(
          fontFamily: displayFontFamily,
          fontSize: 26,
          fontWeight: FontWeight.w700,
          letterSpacing: -.4),
      headlineLarge: t.headlineLarge?.copyWith(
          fontFamily: displayFontFamily,
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -.4),
      headlineMedium: t.headlineMedium?.copyWith(
          fontFamily: displayFontFamily,
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: -.3),
      headlineSmall: t.headlineSmall?.copyWith(
          fontFamily: displayFontFamily,
          fontSize: 23,
          fontWeight: FontWeight.w700,
          letterSpacing: -.3),
      titleLarge: t.titleLarge?.copyWith(
          fontFamily: displayFontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -.2),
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
    required Color ctaBackground,
    required Color ctaForeground,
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
      // InkSparkle ilk dokunuşta shader derlediği için Android'de takılma
      // yapıyordu; InkRipple hafif ve anında.
      splashFactory: InkRipple.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
      }),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: strongText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: displayFontFamily,
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -.2,
          color: strongText,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 0 : 1,
        shadowColor: const Color(0x223B2C10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: BorderSide(color: outline.withValues(alpha: isDark ? 1 : .8)),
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
          backgroundColor: ctaBackground,
          foregroundColor: ctaForeground,
          disabledBackgroundColor: ctaBackground.withValues(alpha: .38),
          disabledForegroundColor: ctaForeground.withValues(alpha: .55),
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
          backgroundColor: ctaBackground,
          foregroundColor: ctaForeground,
          disabledBackgroundColor: ctaBackground.withValues(alpha: .38),
          disabledForegroundColor: ctaForeground.withValues(alpha: .55),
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
        elevation: 0,
        shadowColor: Colors.transparent,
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
      onPrimaryContainer: const Color(0xFF6B511C),
      secondary: accent,
      onSecondary: onGold,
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
      surfaceContainerHigh: const Color(0xFFEDE6D8),
      onSurface: textPrimaryLight,
      onSurfaceVariant: textSecondaryLight,
      outline: const Color(0xFFD9CFBC),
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
      ctaBackground: accent,
      ctaForeground: onGold,
    );
  }

  static ThemeData get darkTheme {
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.dark,
    ).copyWith(
      primary: primaryOnDark,
      onPrimary: const Color(0xFF1A1405),
      primaryContainer: const Color(0xFF2E2716),
      onPrimaryContainer: const Color(0xFFF0DFAE),
      secondary: const Color(0xFFD6B46A),
      onSecondary: const Color(0xFF3A2600),
      secondaryContainer: const Color(0xFF3A3020),
      onSecondaryContainer: const Color(0xFFF0DFAE),
      tertiary: const Color(0xFF7CC79E),
      onTertiary: const Color(0xFF00382A),
      surface: bgCard,
      surfaceContainerLowest: bgDark,
      surfaceContainerLow: bgSurface,
      surfaceContainer: bgSurface,
      surfaceContainerHigh: const Color(0xFF2E2A24),
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      outline: const Color(0xFF423D34),
      outlineVariant: borderDarkMode,
      surfaceTint: Colors.transparent,
      error: const Color(0xFFF08A80),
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
      navIndicator: const Color(0xFF2E2716),
      snackBg: bgSurface,
      ctaBackground: primaryOnDark,
      ctaForeground: const Color(0xFF1A1405),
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

  /// Hero kartlarının üzerindeki metin ve detay renkleri.
  Color get heroFg => AppTheme.heroForeground(isDarkMode);
  Color get heroFgSoft => AppTheme.heroForegroundSoft(isDarkMode);
  Color get heroTrack => AppTheme.heroTrack(isDarkMode);
  Color get heroAccent => AppTheme.heroAccent(isDarkMode);

  /// Hero kartının tam dekorasyonu: şampanya degrade, altın kılcal
  /// çerçeve ve sıcak gölge.
  BoxDecoration heroDecoration({double radius = 28}) => BoxDecoration(
        gradient: appHeroGradient,
        borderRadius: BorderRadius.circular(radius),
        border: AppTheme.heroBorder(isDarkMode),
        boxShadow: AppTheme.heroShadow(isDarkMode),
      );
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
          side: BorderSide(
            color: context.isDarkMode
                ? context.appOutline
                : context.appOutline.withValues(alpha: .75),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? child
            : InkWell(onTap: onTap, borderRadius: borderRadius, child: child),
      ),
    );
  }
}
