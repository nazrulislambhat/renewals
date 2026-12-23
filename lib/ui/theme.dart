import 'package:flutter/material.dart';

/// Colours the Material scheme has no slot for.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.paper,
    required this.paperBack,
    required this.paperEdge,
    required this.ink,
    required this.muted,
    required this.faint,
    required this.chip,
    required this.paid,
    required this.accent,
    required this.onAccent,
  });

  final Color background, paper, paperBack, paperEdge;
  final Color ink, muted, faint, chip, paid;

  /// Pocket indigo, for today, main buttons and selections.
  final Color accent, onAccent;

  static const light = AppColors(
    background: Color(0xFFF7F7F8),
    paper: Color(0xFFFFFFFF),
    paperBack: Color(0xFFF6F5F2),
    paperEdge: Color(0xFFE3E3E6),
    ink: Color(0xFF111113),
    muted: Color(0xFF66666E), // 5.3:1 on the background
    faint: Color(0xFFB4B4BC), // only for days outside the month
    chip: Color(0xFFECECEF),
    paid: Color(0xFF15803D),
    accent: Color(0xFF2B2FA8),
    onAccent: Color(0xFFFFFFFF),
  );

  static const dark = AppColors(
    background: Color(0xFF0E0E10),
    paper: Color(0xFF1B1B1E),
    paperBack: Color(0xFF2B2B2F),
    paperEdge: Color(0xFF34343A),
    ink: Color(0xFFF4F4F6),
    muted: Color(0xFFA3A3AD),
    faint: Color(0xFF55555E),
    chip: Color(0xFF29292E),
    paid: Color(0xFF4ADE80),
    accent: Color(0xFFAEB8FF),
    onAccent: Color(0xFF14153D),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? AppColors.light : AppColors.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF2B2FA8),
        brightness: brightness,
      ).copyWith(
        primary: c.accent,
        onPrimary: c.onAccent,
        surface: c.background,
        onSurface: c.ink,
        onSurfaceVariant: c.muted,
      );
  final radius = BorderRadius.circular(14);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: c.background,
    fontFamily: 'Inter',
    extensions: [c],
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: c.ink,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        side: BorderSide(color: c.paperEdge),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.paper,
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: c.paperEdge),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: c.paperEdge),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.background,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.background,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
