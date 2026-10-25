import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  AppTheme._();

  static const Color primaryLight = Color(0xFFDDF3EB);
  static const Color primary = Color(0xFF167C66);
  static const Color primaryDark = Color(0xFF105B4C);
  static const Color accentLight = Color(0xFFE4F1EC);
  static const Color accent = Color(0xFF398A75);
  static const Color accentDark = Color(0xFF245E50);
  static const Color coralLight = Color(0xFFFBE8E2);
  static const Color coral = Color(0xFFBA634D);
  static const Color coralDark = Color(0xFF834331);
  static const Color tealLight = primaryLight;
  static const Color teal = primary;
  static const Color tealDark = primaryDark;
  static const Color amberLight = Color(0xFFFFF0D7);
  static const Color amber = Color(0xFFAC772B);
  static const Color amberDark = Color(0xFF79511D);
  static const Color bgLight = Color(0xFFF4F7F5);
  static const Color bgCardLight = Color(0xFFFFFFFF);
  static const Color bgSurfaceLight = Color(0xFFEAF1ED);
  static const Color border = Color(0xFFD8E3DE);
  static const Color textPrimaryLight = Color(0xFF1D2925);
  static const Color textSecondaryLight = Color(0xFF52645D);
  static const Color textMutedLight = Color(0xFF687A72);
  static const Color error = Color(0xFFB94F70);
  static const Color success = teal;
  static const Color warning = amber;

  static const Color levelA1 = Color(0xFF8062DD);
  static const Color levelA2 = Color(0xFF6E63C7);
  static const Color levelB1 = Color(0xFF597BAA);
  static const Color levelB2 = Color(0xFF466993);
  static const Color levelC1 = Color(0xFF9B70D3);
  static const Color levelC2 = Color(0xFFAA79C8);

  static const Color bgDark = Color(0xFF121920);
  static const Color bgCard = Color(0xFF1A252D);
  static const Color bgSurface = Color(0xFF222F38);
  static const Color textPrimary = Color(0xFFF0F4F5);
  static const Color textSecondary = Color(0xFFB8C4CA);
  static const Color textMuted = Color(0xFF8F9DA4);

  static ThemeData get lightTheme {
    final base = ThemeData.light(useMaterial3: true);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: teal,
      brightness: Brightness.light,
    ).copyWith(
      primary: teal,
      onPrimary: const Color(0xFFFFFFFF),
      primaryContainer: tealLight,
      onPrimaryContainer: tealDark,
      secondary: accent,
      onSecondary: const Color(0xFFFFFFFF),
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
          foregroundColor: const Color(0xFFFFFFFF),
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
    const background = Color(0xFF121920);
    const surface = Color(0xFF1A252D);
    const surfaceRaised = Color(0xFF222F38);
    const outline = Color(0xFF3B4A54);
    const onSurface = Color(0xFFF0F4F5);
    const onSurfaceVariant = Color(0xFFB8C4CA);
    const mint = Color(0xFF56C9A5);
    final base = ThemeData.dark(useMaterial3: true);
    final scheme = ColorScheme.fromSeed(
      seedColor: mint,
      brightness: Brightness.dark,
    ).copyWith(
      primary: mint,
      onPrimary: const Color(0xFF10251F),
      primaryContainer: const Color(0xFF24483E),
      onPrimaryContainer: const Color(0xFFDDF7EF),
      secondary: onSurfaceVariant,
      onSecondary: background,
      secondaryContainer: const Color(0xFF303C44),
      onSecondaryContainer: onSurface,
      tertiary: mint,
      onTertiary: const Color(0xFF10251F),
      surface: surface,
      surfaceContainerLowest: background,
      surfaceContainerLow: surface,
      surfaceContainer: surfaceRaised,
      onSurface: onSurface,
      onSurfaceVariant: onSurfaceVariant,
      outline: outline,
      outlineVariant: outline,
      surfaceTint: mint,
      error: const Color(0xFFFF9AAF),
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
          borderSide: const BorderSide(color: mint, width: 1.5),
        ),
        hintStyle: GoogleFonts.nunito(color: onSurfaceVariant),
        labelStyle: GoogleFonts.nunito(color: onSurfaceVariant),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: mint,
          foregroundColor: const Color(0xFF10251F),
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
        indicatorColor: const Color(0xFF24483E),
        labelTextStyle:
            WidgetStateProperty.resolveWith((states) => GoogleFonts.nunito(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: states.contains(WidgetState.selected)
                      ? const Color(0xFFDDF7EF)
                      : onSurfaceVariant,
                )),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? mint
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
