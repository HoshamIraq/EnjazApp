import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:flutter/material.dart';

/// بناء الثيم الفاتح والداكن لتطبيق إنجاز وفق 06_DESIGN_SYSTEM.md.
abstract final class EnjazTheme {
  static const String fontFamily = 'Cairo';

  static ThemeData light() => _build(Brightness.light, EnjazColors.light);

  static ThemeData dark() => _build(Brightness.dark, EnjazColors.dark);

  static ThemeData _build(Brightness brightness, EnjazColors tokens) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: tokens.primary,
      onPrimary: isDark ? const Color(0xFF17182E) : Colors.white,
      secondary: tokens.secondary,
      onSecondary: isDark ? const Color(0xFF111225) : Colors.white,
      tertiary: tokens.accent,
      onTertiary: isDark ? const Color(0xFF111225) : Colors.white,
      error: tokens.danger,
      onError: isDark ? const Color(0xFF111225) : Colors.white,
      surface: tokens.surface,
      onSurface: tokens.text,
      surfaceContainerLowest: tokens.bg,
      surfaceContainerLow: tokens.surface,
      surfaceContainer: isDark
          ? const Color(0xFF232742)
          : const Color(0xFFF0EEF9),
      surfaceContainerHigh: isDark
          ? const Color(0xFF2B3050)
          : const Color(0xFFE9E6F7),
      onSurfaceVariant: tokens.muted,
      outline: tokens.border,
      outlineVariant: tokens.border,
    );

    final textTheme = _buildTextTheme(tokens);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.bg,
      textTheme: textTheme,
      extensions: [tokens],
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.bg,
        foregroundColor: tokens.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.headlineSmall,
      ),
      cardTheme: CardThemeData(
        color: tokens.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EnjazRadius.card),
          side: BorderSide(color: tokens.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: EnjazSpacing.md,
          vertical: EnjazSpacing.sm,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: tokens.muted),
        labelStyle: textTheme.bodyMedium?.copyWith(color: tokens.muted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(EnjazRadius.field),
          borderSide: BorderSide(color: tokens.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(EnjazRadius.field),
          borderSide: BorderSide(color: tokens.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(EnjazRadius.field),
          borderSide: BorderSide(color: tokens.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(EnjazRadius.field),
          borderSide: BorderSide(color: tokens.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(EnjazRadius.field),
          borderSide: BorderSide(color: tokens.danger, width: 1.6),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.border,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? tokens.surface : tokens.text,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: isDark ? tokens.text : Colors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EnjazRadius.field),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: tokens.surface,
        indicatorColor: tokens.primary.withValues(alpha: isDark ? 0.22 : 0.14),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium?.copyWith(
            color: selected ? tokens.primary : tokens.muted,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? tokens.primary : tokens.muted,
            size: 24,
          );
        }),
      ),
    );
  }

  static TextTheme _buildTextTheme(EnjazColors tokens) {
    const tabular = [FontFeature.tabularFigures()];
    return TextTheme(
      displaySmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 28,
        height: 1.35,
        fontWeight: FontWeight.w700,
        color: tokens.text,
        fontFeatures: tabular,
      ),
      headlineMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 24,
        height: 1.4,
        fontWeight: FontWeight.w700,
        color: tokens.text,
        fontFeatures: tabular,
      ),
      headlineSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 20,
        height: 1.4,
        fontWeight: FontWeight.w600,
        color: tokens.text,
        fontFeatures: tabular,
      ),
      titleMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 16,
        height: 1.5,
        fontWeight: FontWeight.w600,
        color: tokens.text,
        fontFeatures: tabular,
      ),
      titleSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        height: 1.5,
        fontWeight: FontWeight.w600,
        color: tokens.text,
        fontFeatures: tabular,
      ),
      bodyLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 16,
        height: 1.6,
        fontWeight: FontWeight.w400,
        color: tokens.text,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        height: 1.6,
        fontWeight: FontWeight.w400,
        color: tokens.text,
      ),
      bodySmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        height: 1.5,
        fontWeight: FontWeight.w400,
        color: tokens.muted,
      ),
      labelLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        height: 1.4,
        fontWeight: FontWeight.w600,
        color: tokens.text,
      ),
      labelMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        height: 1.4,
        fontWeight: FontWeight.w600,
        color: tokens.muted,
        fontFeatures: tabular,
      ),
    );
  }
}
