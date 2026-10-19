import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  AppTheme._();

  static const Color primaryLight = Color(0xFFEADBC5);
  static const Color primary = Color(0xFF896847);
  static const Color primaryDark = Color(0xFF62492F);
  static const Color accentLight = Color(0xFFECE2D2);
  static const Color accent = Color(0xFFA27B52);
  static const Color accentDark = Color(0xFF775735);
  static const Color coralLight = Color(0xFFF2E0D4);
  static const Color coral = Color(0xFFB87356);
  static const Color coralDark = Color(0xFF90543C);
  static const Color tealLight = Color(0xFFE8E2D5);
  static const Color teal = Color(0xFF777666);
  static const Color tealDark = Color(0xFF5D5B4D);
  static const Color amberLight = Color(0xFFF2E5CC);
  static const Color amber = Color(0xFFB18447);
  static const Color amberDark = Color(0xFF805D31);
  static const Color bgLight = Color(0xFFF5F0E7);
  static const Color bgCardLight = Color(0xFFFFFCF6);
  static const Color bgSurfaceLight = Color(0xFFEDE4D7);
  static const Color border = Color(0xFFDED3C2);
  static const Color textPrimaryLight = Color(0xFF332A20);
  static const Color textSecondaryLight = Color(0xFF766B5D);
  static const Color textMutedLight = Color(0xFF918575);
  static const Color error = Color(0xFFB4614E);
  static const Color success = Color(0xFF718266);
  static const Color warning = amber;

  static const Color levelA1 = Color(0xFF899275);
  static const Color levelA2 = Color(0xFF8B8462);
  static const Color levelB1 = Color(0xFF777666);
  static const Color levelB2 = Color(0xFF625E4E);
  static const Color levelC1 = Color(0xFFB87356);
  static const Color levelC2 = Color(0xFFB18447);

  static const Color bgDark = bgLight;
  static const Color bgCard = bgCardLight;
  static const Color bgSurface = bgSurfaceLight;
  static const Color textPrimary = textPrimaryLight;
  static const Color textSecondary = textSecondaryLight;
  static const Color textMuted = textMutedLight;

  static ThemeData get lightTheme {
    final base = ThemeData.light(useMaterial3: true);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.light,
    ).copyWith(
      primary: primary,
      onPrimary: const Color(0xFFFFFCF7),
      primaryContainer: primaryLight,
      onPrimaryContainer: primaryDark,
      secondary: accent,
      onSecondary: const Color(0xFFFFFCF7),
      secondaryContainer: accentLight,
      onSecondaryContainer: accentDark,
      surface: bgCardLight,
      surfaceContainerLowest: bgCardLight,
      surfaceContainerLow: bgSurfaceLight,
      surfaceContainer: bgSurfaceLight,
      onSurface: textPrimaryLight,
      error: error,
      onError: bgCardLight,
    );

    return base.copyWith(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bgLight,
      textTheme: GoogleFonts.nunitoTextTheme(base.textTheme).copyWith(
        displayLarge: GoogleFonts.nunito(
          fontSize: 32,
          fontWeight: FontWeight.w800,
          color: textPrimaryLight,
        ),
        displayMedium: GoogleFonts.lora(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: textPrimaryLight,
        ),
        headlineLarge: GoogleFonts.lora(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: textPrimaryLight,
        ),
        headlineMedium: GoogleFonts.lora(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: textPrimaryLight,
        ),
        bodyLarge: GoogleFonts.nunito(
          fontSize: 16,
          color: textPrimaryLight,
        ),
        bodyMedium: GoogleFonts.nunito(
          fontSize: 14,
          color: textSecondaryLight,
        ),
        labelLarge: GoogleFonts.nunito(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: textPrimaryLight,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bgLight,
        foregroundColor: textPrimaryLight,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: GoogleFonts.lora(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: textPrimaryLight,
        ),
      ),
      cardTheme: CardThemeData(
        color: bgCardLight,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: border),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bgCardLight,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: error),
        ),
        hintStyle: GoogleFonts.nunito(color: textMutedLight),
        labelStyle: GoogleFonts.nunito(color: textSecondaryLight),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: bgCardLight,
          elevation: 0,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.nunito(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          side: BorderSide(color: primary),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.nunito(fontWeight: FontWeight.w700),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: bgCardLight,
        elevation: 0,
        indicatorColor: primaryLight,
        labelTextStyle:
            WidgetStateProperty.resolveWith((states) => GoogleFonts.nunito(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: states.contains(WidgetState.selected)
                      ? primaryDark
                      : textMutedLight,
                )),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? primary
                  : textMutedLight,
              size: 24,
            )),
      ),
      dividerTheme: const DividerThemeData(color: border, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: primaryDark,
        contentTextStyle: GoogleFonts.nunito(color: bgCardLight),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  static ThemeData get darkTheme {
    const background = Color(0xFF171819);
    const surface = Color(0xFF202224);
    const surfaceRaised = Color(0xFF2A2C2F);
    const outline = Color(0xFF48443E);
    const onSurface = Color(0xFFF4EEE5);
    const onSurfaceVariant = Color(0xFFC2B7A7);
    const warmGold = Color(0xFFD4A968);
    const warmGoldDark = Color(0xFF493720);
    const warmGoldText = Color(0xFFF2DDB8);
    final base = ThemeData.dark(useMaterial3: true);
    final scheme = ColorScheme.fromSeed(
      seedColor: warmGold,
      brightness: Brightness.dark,
    ).copyWith(
      primary: warmGold,
      onPrimary: const Color(0xFF211A10),
      primaryContainer: warmGoldDark,
      onPrimaryContainer: warmGoldText,
      secondary: const Color(0xFFB89A6A),
      onSecondary: const Color(0xFF211A10),
      secondaryContainer: const Color(0xFF382C1B),
      onSecondaryContainer: const Color(0xFFE7D1AA),
      tertiary: const Color(0xFFA88D69),
      onTertiary: const Color(0xFF211A10),
      surface: surface,
      surfaceContainerLowest: background,
      surfaceContainerLow: surface,
      surfaceContainer: surfaceRaised,
      onSurface: onSurface,
      onSurfaceVariant: onSurfaceVariant,
      outline: outline,
      outlineVariant: outline,
      surfaceTint: warmGold,
      error: const Color(0xFFF2A596),
    );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      textTheme: GoogleFonts.nunitoTextTheme(base.textTheme).apply(
        bodyColor: onSurface,
        displayColor: onSurface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: GoogleFonts.lora(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: outline),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceRaised,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: warmGold, width: 1.5),
        ),
        hintStyle: GoogleFonts.nunito(color: onSurfaceVariant),
        labelStyle: GoogleFonts.nunito(color: onSurfaceVariant),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: warmGold,
          foregroundColor: const Color(0xFF211A10),
          elevation: 0,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.nunito(fontWeight: FontWeight.w700),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        elevation: 0,
        indicatorColor: warmGoldDark,
        labelTextStyle:
            WidgetStateProperty.resolveWith((states) => GoogleFonts.nunito(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: states.contains(WidgetState.selected)
                      ? warmGoldText
                      : onSurfaceVariant,
                )),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? warmGold
                  : onSurfaceVariant,
              size: 24,
            )),
      ),
      dividerTheme: const DividerThemeData(color: outline, thickness: 1),
    );
  }
}

extension AppThemeColorRoles on BuildContext {
  Color get appPrimaryDark => Theme.of(this).brightness == Brightness.dark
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
}
