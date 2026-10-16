import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  AppTheme._();

  static const Color primaryLight = Color(0xFFEAE2D3);
  static const Color primary = Color(0xFF777C5A);
  static const Color primaryDark = Color(0xFF5E6245);
  static const Color accentLight = Color(0xFFE3EADD);
  static const Color accent = Color(0xFF718B68);
  static const Color accentDark = Color(0xFF526B4C);
  static const Color coralLight = Color(0xFFF5E1D8);
  static const Color coral = Color(0xFFBD7057);
  static const Color coralDark = Color(0xFF96543F);
  static const Color tealLight = Color(0xFFDDEBE7);
  static const Color teal = Color(0xFF56877F);
  static const Color tealDark = Color(0xFF3F6B65);
  static const Color amberLight = Color(0xFFF3E8CE);
  static const Color amber = Color(0xFFB88743);
  static const Color amberDark = Color(0xFF89642E);
  static const Color bgLight = Color(0xFFF7F3EA);
  static const Color bgCardLight = Color(0xFFFFFDF7);
  static const Color bgSurfaceLight = Color(0xFFEAE2D3);
  static const Color border = Color(0xFFE5DCCB);
  static const Color textPrimaryLight = Color(0xFF302B25);
  static const Color textSecondaryLight = Color(0xFF827B70);
  static const Color textMutedLight = Color(0xFF948B7E);
  static const Color error = Color(0xFFB86250);
  static const Color success = Color(0xFF56877F);
  static const Color warning = amber;

  static const Color levelA1 = Color(0xFF7D9A70);
  static const Color levelA2 = Color(0xFF718B68);
  static const Color levelB1 = Color(0xFF56877F);
  static const Color levelB2 = Color(0xFF3F6B65);
  static const Color levelC1 = Color(0xFFBD7057);
  static const Color levelC2 = Color(0xFFB88743);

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
    const background = Color(0xFF171916);
    const surface = Color(0xFF22251F);
    const surfaceRaised = Color(0xFF2B2F28);
    const outline = Color(0xFF41463C);
    const onSurface = Color(0xFFF2EEE5);
    const onSurfaceVariant = Color(0xFFB9B6AA);
    final base = ThemeData.dark(useMaterial3: true);
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.dark,
    ).copyWith(
      primary: const Color(0xFFB5C18E),
      onPrimary: const Color(0xFF202319),
      primaryContainer: const Color(0xFF39412D),
      onPrimaryContainer: const Color(0xFFE2EACD),
      secondary: const Color(0xFFA9C6B6),
      surface: surface,
      surfaceContainerLowest: background,
      surfaceContainerLow: surface,
      surfaceContainer: surfaceRaised,
      onSurface: onSurface,
      onSurfaceVariant: onSurfaceVariant,
      outline: outline,
      outlineVariant: outline,
      error: const Color(0xFFFFB4A2),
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
          borderSide: BorderSide(color: Color(0xFFB5C18E), width: 1.5),
        ),
        hintStyle: GoogleFonts.nunito(color: onSurfaceVariant),
        labelStyle: GoogleFonts.nunito(color: onSurfaceVariant),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFB5C18E),
          foregroundColor: const Color(0xFF202319),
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
        indicatorColor: const Color(0xFF39412D),
        labelTextStyle:
            WidgetStateProperty.resolveWith((states) => GoogleFonts.nunito(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: states.contains(WidgetState.selected)
                      ? const Color(0xFFE2EACD)
                      : onSurfaceVariant,
                )),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? const Color(0xFFB5C18E)
                  : onSurfaceVariant,
              size: 24,
            )),
      ),
      dividerTheme: const DividerThemeData(color: outline, thickness: 1),
    );
  }
}

extension AppThemeColorRoles on BuildContext {
  Color get appBackground => Theme.of(this).scaffoldBackgroundColor;
  Color get appSurface => Theme.of(this).colorScheme.surface;
  Color get appSurfaceVariant => Theme.of(this).colorScheme.surfaceContainerLow;
  Color get appOutline => Theme.of(this).colorScheme.outlineVariant;
  Color get appOnSurface => Theme.of(this).colorScheme.onSurface;
  Color get appOnSurfaceVariant => Theme.of(this).colorScheme.onSurfaceVariant;
  Color get appOnSurfaceMuted =>
      Theme.of(this).colorScheme.onSurfaceVariant.withValues(alpha: .72);
}
