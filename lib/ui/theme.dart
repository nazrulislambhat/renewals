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
    required this.line,
    required this.chip,
    required this.ring,
    required this.button,
    required this.onButton,
    required this.accent,
    required this.onAccent,
    required this.red,
    required this.paid,
    required this.shadow,
    required this.stack,
    required this.stackEnd,
    required this.pageBorder,
    required this.lift,
  });

  final Color background, paper, paperBack, paperEdge;
  final Color ink, muted, faint, line, chip, ring, paid;

  /// Main buttons and anything selected.
  final Color button, onButton;

  /// Calendar red as a fill: today, and the tick in the logo.
  final Color accent, onAccent;

  /// Calendar red as text: Sundays, errors and deleting.
  final Color red;

  /// How dark the shadow under a turning page is.
  final double shadow;

  /// The pages waiting under the calendar, nearest first.
  final Color stack, stackEnd;

  /// Barely there; keeps the page's edge visible while it turns.
  final Color pageBorder;

  /// How dark the shadow under the whole calendar is.
  final double lift;

  static const light = AppColors(
    background: Color(0xFFECEEEF),
    paper: Color(0xFFFFFFFF),
    paperBack: Color(0xFFFAFBFB),
    paperEdge: Color(0xFFDFE2E4),
    ink: Color(0xFF16181A),
    muted: Color(0xFF5B6167), // 5.4:1 on the background
    faint: Color(0xFF8B9197), // only for days outside the month
    line: Color(0xFFD5D9DB),
    chip: Color(0xFFDDE1E3),
    ring: Color(0xFF8E959A),
    button: Color(0xFF16181A),
    onButton: Color(0xFFFFFFFF),
    accent: Color(0xFFC81E25),
    onAccent: Color(0xFFFFFFFF),
    red: Color(0xFFC81E25),
    paid: Color(0xFF1B6B43),
    shadow: 0.2,
    stack: Color(0xFFE4E6E7),
    stackEnd: Color(0xFFD8DBDD),
    pageBorder: Color(0xFFF3F4F5),
    lift: 0.24,
  );

  static const dark = AppColors(
    background: Color(0xFF121416),
    paper: Color(0xFF1E2124),
    paperBack: Color(0xFF454B50),
    paperEdge: Color(0xFF2A2E31),
    ink: Color(0xFFF1F3F4),
    muted: Color(0xFFA6ADB3),
    faint: Color(0xFF777F86),
    line: Color(0xFF2E3338),
    chip: Color(0xFF31363A),
    ring: Color(0xFF7E868D),
    button: Color(0xFFF1F3F4),
    onButton: Color(0xFF16181A),
    accent: Color(0xFFD2323A),
    onAccent: Color(0xFFFFFFFF),
    red: Color(0xFFFF8A84),
    paid: Color(0xFF6FD3A0),
    shadow: 0.5,
    stack: Color(0xFF191B1E),
    stackEnd: Color(0xFF16181A),
    pageBorder: Color(0xFF24282B),
    lift: 0.6,
  );

  /// Phones: plain white or black pages, and red that means something.
  static const phoneLight = AppColors(
    background: Color(0xFFFFFFFF),
    paper: Color(0xFFFFFFFF),
    paperBack: Color(0xFFFAFBFB),
    paperEdge: Color(0xFFDFE2E4),
    ink: Color(0xFF17181C),
    muted: Color(0xFF5B6066),
    faint: Color(0xFF8B9197),
    line: Color(0xFFD9DCDE),
    chip: Color(0xFFECEEEF),
    ring: Color(0xFF17181C),
    button: Color(0xFF17181C),
    onButton: Color(0xFFFFFFFF),
    accent: Color(0xFFC5161D),
    onAccent: Color(0xFFFFFFFF),
    red: Color(0xFFC5161D),
    paid: Color(0xFF1B6B43),
    shadow: 0.2,
    stack: Color(0xFFE4E6E7),
    stackEnd: Color(0xFFD8DBDD),
    pageBorder: Color(0xFFF3F4F5),
    lift: 0.24,
  );

  static const phoneDark = AppColors(
    background: Color(0xFF17181C),
    paper: Color(0xFF17181C),
    paperBack: Color(0xFF454B50),
    paperEdge: Color(0xFF2B2D34),
    ink: Color(0xFFFFFFFF),
    muted: Color(0xFFB4B8BF),
    faint: Color(0xFF777F86),
    line: Color(0xFF4A4D55),
    chip: Color(0xFF2B2D34),
    ring: Color(0xFFFFFFFF),
    button: Color(0xFFFFFFFF),
    onButton: Color(0xFF17181C),
    accent: Color(0xFFC5161D),
    onAccent: Color(0xFFFFFFFF),
    red: Color(0xFFFF7A74),
    paid: Color(0xFF6FD3A0),
    shadow: 0.5,
    stack: Color(0xFF191B1E),
    stackEnd: Color(0xFF16181A),
    pageBorder: Color(0xFF24282B),
    lift: 0.6,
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

const _family = 'Instrument Sans';

/// Instrument Sans has no rupee sign, so that one comes from Inter.
const _fallback = ['Rupee'];

/// Computers and large tablets show the calendar; [phone] is for the rest.
ThemeData buildTheme(Brightness brightness, {bool phone = false}) {
  final c = switch ((brightness, phone)) {
    (Brightness.light, false) => AppColors.light,
    (Brightness.dark, false) => AppColors.dark,
    (Brightness.light, true) => AppColors.phoneLight,
    (Brightness.dark, true) => AppColors.phoneDark,
  };
  final scheme =
      ColorScheme.fromSeed(
        seedColor: c.muted,
        brightness: brightness,
        dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
      ).copyWith(
        primary: c.button,
        onPrimary: c.onButton,
        secondaryContainer: c.chip,
        onSecondaryContainer: c.ink,
        surface: c.background,
        onSurface: c.ink,
        onSurfaceVariant: c.muted,
        outlineVariant: c.line,
        error: c.red,
      );
  TextStyle text(double size, FontWeight weight, [Color? color]) => TextStyle(
    fontFamily: _family,
    fontFamilyFallback: _fallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
  );
  final field = BorderRadius.circular(phone ? 18 : 16);
  final OutlinedBorder pill = phone
      ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))
      : const StadiumBorder();
  final edge = phone
      ? BorderSide(color: c.ink, width: 2)
      : BorderSide(color: c.line);
  Color picked(Set<WidgetState> s, Color on, Color off) =>
      s.contains(WidgetState.selected) ? on : off;
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: c.background,
    fontFamily: _family,
    fontFamilyFallback: _fallback,
    extensions: [c],
    dividerTheme: DividerThemeData(color: c.line, thickness: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text(
        21,
        FontWeight.w600,
        c.ink,
      ).copyWith(letterSpacing: -0.4),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: c.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: c.button,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(size: 22, color: picked(s, c.onButton, c.muted)),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => text(12, FontWeight.w600, picked(s, c.ink, c.muted)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: phone ? c.accent : null,
        foregroundColor: phone ? c.onAccent : null,
        minimumSize: Size.fromHeight(phone ? 64 : 56),
        shape: pill,
        textStyle: text(phone ? 20 : 17, FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: Size.fromHeight(phone ? 64 : 56),
        foregroundColor: c.ink,
        shape: pill,
        side: phone
            ? BorderSide(color: c.ink, width: 2.5)
            : BorderSide(color: c.faint, width: 1.5),
        textStyle: text(phone ? 20 : 17, FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.ink,
        textStyle: text(15, FontWeight.w600),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: phone ? c.background : c.chip,
      selectedColor: c.button,
      showCheckmark: false,
      side: phone ? edge : BorderSide.none,
      shape: phone
          ? RoundedRectangleBorder(borderRadius: field)
          : const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
      labelStyle: text(
        15,
        FontWeight.w600,
        WidgetStateColor.resolveWith((s) => picked(s, c.onButton, c.ink)),
      ),
      iconTheme: IconThemeData(color: c.ink, size: 18),
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: text(16, FontWeight.w500, c.ink),
      subtitleTextStyle: text(14, FontWeight.w400, c.muted),
      iconColor: c.ink,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.paper,
      labelStyle: TextStyle(color: c.muted),
      border: OutlineInputBorder(borderRadius: field, borderSide: edge),
      enabledBorder: OutlineInputBorder(borderRadius: field, borderSide: edge),
      focusedBorder: OutlineInputBorder(
        borderRadius: field,
        borderSide: BorderSide(color: c.ink, width: phone ? 3 : 2),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.background,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: c.faint,
      constraints: const BoxConstraints(maxWidth: 560),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.background,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: text(22, FontWeight.w600, c.ink),
      contentTextStyle: text(16, FontWeight.w400, c.muted),
    ),
    datePickerTheme: DatePickerThemeData(backgroundColor: c.background),
    timePickerTheme: TimePickerThemeData(backgroundColor: c.background),
    popupMenuTheme: PopupMenuThemeData(
      color: c.paper,
      surfaceTintColor: Colors.transparent,
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => picked(s, c.button, Colors.transparent),
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => picked(s, c.button, c.muted),
      ),
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => picked(s, c.onButton, c.muted),
      ),
      thumbIcon: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? Icon(Icons.check_rounded, color: c.button)
            : null,
      ),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => picked(s, c.ink, c.ring),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
