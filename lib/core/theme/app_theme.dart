import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palette « marché du soir » : pierre, encre, olive — pas de vert Material ni look template.
class AppTheme {
  static const Color ink = Color(0xFF1A1D18);
  static const Color muted = Color(0xFF5C6158);
  static const Color stone = Color(0xFFF2F1EC);
  static const Color paper = Color(0xFFFAFAF7);
  static const Color olive = Color(0xFF3E5638);
  static const Color oliveSoft = Color(0xFFD8E0D4);
  static const Color line = Color(0xFFD9D6CE);

  static ThemeData light() {
    final scheme = ColorScheme.light(
      primary: olive,
      onPrimary: paper,
      primaryContainer: oliveSoft,
      onPrimaryContainer: ink,
      secondary: const Color(0xFF5A5348),
      onSecondary: paper,
      secondaryContainer: const Color(0xFFE8E4DB),
      onSecondaryContainer: ink,
      tertiary: const Color(0xFF6B4F3A),
      surface: paper,
      onSurface: ink,
      onSurfaceVariant: muted,
      surfaceContainerHighest: const Color(0xFFE8E6DF),
      outline: muted,
      outlineVariant: line,
      error: const Color(0xFF8F2D2D),
    );

    final display = GoogleFonts.newsreader(
      color: ink,
      fontWeight: FontWeight.w600,
      height: 1.2,
      letterSpacing: -0.2,
    );
    final body = GoogleFonts.manrope(
      color: ink,
      height: 1.35,
    );

    final textTheme = TextTheme(
      displaySmall: display.copyWith(fontSize: 32),
      headlineMedium: display.copyWith(fontSize: 26),
      headlineSmall: display.copyWith(fontSize: 22),
      titleLarge: display.copyWith(fontSize: 20, fontWeight: FontWeight.w600),
      titleMedium: body.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
      titleSmall: body.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
      bodyLarge: body.copyWith(fontSize: 16),
      bodyMedium: body.copyWith(fontSize: 14),
      bodySmall: body.copyWith(fontSize: 12, color: muted),
      labelLarge: body.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
      labelMedium: body.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: muted),
      labelSmall: body.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: muted),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: stone,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: stone,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: display.copyWith(fontSize: 22),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: line),
        ),
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: paper,
        selectedColor: oliveSoft,
        side: const BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: body.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: paper,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: olive, width: 1.4),
        ),
        hintStyle: body.copyWith(color: muted, fontSize: 14),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: paper,
        elevation: 0,
        indicatorColor: oliveSoft,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStatePropertyAll(
          body.copyWith(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: olive,
          foregroundColor: paper,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          textStyle: body.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          side: const BorderSide(color: line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: olive,
        foregroundColor: paper,
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: const DividerThemeData(color: line, thickness: 1, space: 1),
      sliderTheme: SliderThemeData(
        activeTrackColor: olive,
        thumbColor: olive,
        inactiveTrackColor: line,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ink,
        contentTextStyle: body.copyWith(color: paper),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
