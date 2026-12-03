import 'package:flutter/material.dart';

/// مقاييس المسافات المعتمدة في دليل النظام البصري (06_DESIGN_SYSTEM.md).
abstract final class EnjazSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;

  static const double pagePadding = 16;
  static const double gridGap = 12;
  static const double primaryButtonHeight = 52;
  static const double minTouchTarget = 48;
}

/// مقاييس استدارة الحواف المعتمدة في دليل النظام البصري.
abstract final class EnjazRadius {
  static const double field = 12;
  static const double card = 16;
  static const double hero = 24;
  static const double pill = 999;
}

/// مدد الحركة المعتمدة مع احترام تقليل الحركة من النظام.
abstract final class EnjazDurations {
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration success = Duration(milliseconds: 300);

  static Duration effective(BuildContext context, Duration base) {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return disableAnimations ? Duration.zero : base;
  }
}

/// الألوان الدلالية لتطبيق إنجاز عبر ThemeExtension للوضعين الفاتح والداكن.
@immutable
class EnjazColors extends ThemeExtension<EnjazColors> {
  const EnjazColors({
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.success,
    required this.warning,
    required this.danger,
    required this.bg,
    required this.surface,
    required this.text,
    required this.muted,
    required this.border,
    required this.heroStart,
    required this.heroEnd,
    required this.cardShadow,
  });

  final Color primary;
  final Color secondary;
  final Color accent;
  final Color success;
  final Color warning;
  final Color danger;
  final Color bg;
  final Color surface;
  final Color text;
  final Color muted;
  final Color border;
  final Color heroStart;
  final Color heroEnd;
  final Color cardShadow;

  static const light = EnjazColors(
    primary: Color(0xFF6332E8),
    secondary: Color(0xFF2563EB),
    accent: Color(0xFFEC4899),
    success: Color(0xFF087F5B),
    warning: Color(0xFFA85A00),
    danger: Color(0xFFB91C3B),
    bg: Color(0xFFF6F5FC),
    surface: Color(0xFFFFFFFF),
    text: Color(0xFF17182E),
    muted: Color(0xFF555D77),
    border: Color(0xFFE4E3F0),
    heroStart: Color(0xFF5424DB),
    heroEnd: Color(0xFF2468D9),
    cardShadow: Color(0x1217182E),
  );

  static const dark = EnjazColors(
    primary: Color(0xFFB5A1FF),
    secondary: Color(0xFF8CB5FF),
    accent: Color(0xFFF9A8D4),
    success: Color(0xFF65E6B0),
    warning: Color(0xFFFFC36A),
    danger: Color(0xFFFF91A5),
    bg: Color(0xFF111225),
    surface: Color(0xFF1D2036),
    text: Color(0xFFF4F3FF),
    muted: Color(0xFFB7BDD6),
    border: Color(0xFF393C55),
    heroStart: Color(0xFF39218A),
    heroEnd: Color(0xFF24438F),
    cardShadow: Color(0x00000000),
  );

  LinearGradient get heroGradient => LinearGradient(
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
    colors: [heroStart, heroEnd],
  );

  @override
  EnjazColors copyWith({
    Color? primary,
    Color? secondary,
    Color? accent,
    Color? success,
    Color? warning,
    Color? danger,
    Color? bg,
    Color? surface,
    Color? text,
    Color? muted,
    Color? border,
    Color? heroStart,
    Color? heroEnd,
    Color? cardShadow,
  }) {
    return EnjazColors(
      primary: primary ?? this.primary,
      secondary: secondary ?? this.secondary,
      accent: accent ?? this.accent,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      border: border ?? this.border,
      heroStart: heroStart ?? this.heroStart,
      heroEnd: heroEnd ?? this.heroEnd,
      cardShadow: cardShadow ?? this.cardShadow,
    );
  }

  @override
  EnjazColors lerp(covariant ThemeExtension<EnjazColors>? other, double t) {
    if (other is! EnjazColors) return this;
    return EnjazColors(
      primary: Color.lerp(primary, other.primary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      border: Color.lerp(border, other.border, t)!,
      heroStart: Color.lerp(heroStart, other.heroStart, t)!,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t)!,
      cardShadow: Color.lerp(cardShadow, other.cardShadow, t)!,
    );
  }
}

extension EnjazThemeContextX on BuildContext {
  EnjazColors get enjazColors {
    final ext = Theme.of(this).extension<EnjazColors>();
    if (ext != null) return ext;
    return Theme.of(this).brightness == Brightness.dark
        ? EnjazColors.dark
        : EnjazColors.light;
  }
}
