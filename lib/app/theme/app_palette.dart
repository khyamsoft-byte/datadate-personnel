import 'package:flutter/material.dart';

/// پالت‌های سراسری برنامه؛ تمام صفحات از ThemeExtension مشترک استفاده می‌کنند.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.id, required this.label, required this.isDark,
    required this.background, required this.backgroundAlt, required this.surface,
    required this.surfaceAlt, required this.surfaceHigh, required this.border,
    required this.borderStrong, required this.primary, required this.primaryBright,
    required this.primaryDeep, required this.accentGlow, required this.success,
    required this.warning, required this.danger, required this.purple, required this.info,
    required this.textPrimary, required this.textSecondary, required this.textMuted,
    required this.heroGradient, required this.successSoft, required this.dangerSoft,
    required this.purpleSoft,
  });

  final String id, label;
  final bool isDark;
  final Color background, backgroundAlt, surface, surfaceAlt, surfaceHigh;
  final Color border, borderStrong, primary, primaryBright, primaryDeep, accentGlow;
  final Color success, warning, danger, purple, info;
  final Color textPrimary, textSecondary, textMuted;
  final List<Color> heroGradient;
  final Color successSoft, dangerSoft, purpleSoft;

  LinearGradient get primaryGradient => LinearGradient(colors: [primary, primaryBright]);
  LinearGradient get heroFill => LinearGradient(
    colors: heroGradient, begin: Alignment.centerRight, end: Alignment.centerLeft);
  Color get onPrimary => isDark ? const Color(0xFF141416) : Colors.white;

  static const pastelPink = AppPalette(
    id: 'black_lime', label: 'مشکی و لیمویی', isDark: false,
    background: Color(0xFFF4F4F1), backgroundAlt: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF), surfaceAlt: Color(0xFFECECE7), surfaceHigh: Color(0xFFE2E4D8),
    border: Color(0xFFE3E3DC), borderStrong: Color(0xFFC9CBC0),
    primary: Color(0xFF9DBE3F), primaryBright: Color(0xFFBFE35C),
    primaryDeep: Color(0xFF141416), accentGlow: Color(0xFFD8F29A),
    success: Color(0xFF4CAF7D), warning: Color(0xFFE8A33D), danger: Color(0xFFD96C5F),
    purple: Color(0xFF141416), info: Color(0xFF6B9BD1),
    textPrimary: Color(0xFF1C1C1E), textSecondary: Color(0xFF55565E),
    textMuted: Color(0xFF76767E),
    heroGradient: [Color(0xFF141416), Color(0xFF232329), Color(0xFF3A4A1E)],
    successSoft: Color(0xFFE2F2E6), dangerSoft: Color(0xFFF9E7E3), purpleSoft: Color(0xFFEFF6D8),
  );

  static const creamBrown = AppPalette(
    id: 'black_lime_soft', label: 'مشکی و لیمویی ملایم', isDark: false,
    background: Color(0xFFF4F4F1), backgroundAlt: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF), surfaceAlt: Color(0xFFECECE7), surfaceHigh: Color(0xFFE2E4D8),
    border: Color(0xFFE3E3DC), borderStrong: Color(0xFFC9CBC0),
    primary: Color(0xFF9DBE3F), primaryBright: Color(0xFFBFE35C),
    primaryDeep: Color(0xFF141416), accentGlow: Color(0xFFD8F29A),
    success: Color(0xFF4CAF7D), warning: Color(0xFFE8A33D), danger: Color(0xFFD96C5F),
    purple: Color(0xFF141416), info: Color(0xFF6B9BD1),
    textPrimary: Color(0xFF1C1C1E), textSecondary: Color(0xFF55565E),
    textMuted: Color(0xFF76767E),
    heroGradient: [Color(0xFF141416), Color(0xFF232329), Color(0xFF3A4A1E)],
    successSoft: Color(0xFFE2F2E6), dangerSoft: Color(0xFFF9E7E3), purpleSoft: Color(0xFFEFF6D8),
  );

  static const white = AppPalette(
    id: 'black_lime_light', label: 'روشن لیمویی', isDark: false,
    background: Color(0xFFF4F4F1), backgroundAlt: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF), surfaceAlt: Color(0xFFECECE7), surfaceHigh: Color(0xFFE2E4D8),
    border: Color(0xFFE3E3DC), borderStrong: Color(0xFFC9CBC0),
    primary: Color(0xFF9DBE3F), primaryBright: Color(0xFFBFE35C),
    primaryDeep: Color(0xFF141416), accentGlow: Color(0xFFD8F29A),
    success: Color(0xFF4CAF7D), warning: Color(0xFFE8A33D), danger: Color(0xFFD96C5F),
    purple: Color(0xFF141416), info: Color(0xFF6B9BD1),
    textPrimary: Color(0xFF1C1C1E), textSecondary: Color(0xFF55565E),
    textMuted: Color(0xFF76767E),
    heroGradient: [Color(0xFF141416), Color(0xFF232329), Color(0xFF3A4A1E)],
    successSoft: Color(0xFFE2F2E6), dangerSoft: Color(0xFFF9E7E3), purpleSoft: Color(0xFFEFF6D8),
  );

  static const purpleDark = AppPalette(
    id: 'black_lime_dark', label: 'مشکی و لیمویی تیره', isDark: true,
    background: Color(0xFF0E0E10), backgroundAlt: Color(0xFF141416),
    surface: Color(0xFF1B1B1F), surfaceAlt: Color(0xFF232329), surfaceHigh: Color(0xFF2C2C33),
    border: Color(0xFF33333B), borderStrong: Color(0xFF4A4A55),
    primary: Color(0xFFBFE35C), primaryBright: Color(0xFFD2F47E),
    primaryDeep: Color(0xFF8FB83A), accentGlow: Color(0xFFBFE35C),
    success: Color(0xFF4CAF7D), warning: Color(0xFFE8A33D), danger: Color(0xFFD96C5F),
    purple: Color(0xFFBFE35C), info: Color(0xFF6B9BD1),
    textPrimary: Color(0xFFF4F4F1), textSecondary: Color(0xFFC9C9D1),
    textMuted: Color(0xFF8E8E99),
    heroGradient: [Color(0xFF0E0E10), Color(0xFF1B2410), Color(0xFF33451A)],
    successSoft: Color(0xFF1E3327), dangerSoft: Color(0xFF3A2522), purpleSoft: Color(0xFF27331A),
  );

  static const List<AppPalette> all = [pastelPink, creamBrown, white, purpleDark];
  static AppPalette byId(String id) => all.firstWhere((p) => p.id == id, orElse: () => pastelPink);

  @override
  AppPalette copyWith({String? id, String? label, bool? isDark, Color? background,
    Color? backgroundAlt, Color? surface, Color? surfaceAlt, Color? surfaceHigh,
    Color? border, Color? borderStrong, Color? primary, Color? primaryBright,
    Color? primaryDeep, Color? accentGlow, Color? success, Color? warning,
    Color? danger, Color? purple, Color? info, Color? textPrimary, Color? textSecondary,
    Color? textMuted, List<Color>? heroGradient, Color? successSoft, Color? dangerSoft,
    Color? purpleSoft}) => AppPalette(
      id: id ?? this.id, label: label ?? this.label, isDark: isDark ?? this.isDark,
      background: background ?? this.background, backgroundAlt: backgroundAlt ?? this.backgroundAlt,
      surface: surface ?? this.surface, surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh, border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong, primary: primary ?? this.primary,
      primaryBright: primaryBright ?? this.primaryBright, primaryDeep: primaryDeep ?? this.primaryDeep,
      accentGlow: accentGlow ?? this.accentGlow, success: success ?? this.success,
      warning: warning ?? this.warning, danger: danger ?? this.danger, purple: purple ?? this.purple,
      info: info ?? this.info, textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary, textMuted: textMuted ?? this.textMuted,
      heroGradient: heroGradient ?? this.heroGradient, successSoft: successSoft ?? this.successSoft,
      dangerSoft: dangerSoft ?? this.dangerSoft, purpleSoft: purpleSoft ?? this.purpleSoft);

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return copyWith(
      id: t < .5 ? id : other.id, label: t < .5 ? label : other.label,
      isDark: t < .5 ? isDark : other.isDark,
      background: c(background, other.background), backgroundAlt: c(backgroundAlt, other.backgroundAlt),
      surface: c(surface, other.surface), surfaceAlt: c(surfaceAlt, other.surfaceAlt),
      surfaceHigh: c(surfaceHigh, other.surfaceHigh), border: c(border, other.border),
      borderStrong: c(borderStrong, other.borderStrong), primary: c(primary, other.primary),
      primaryBright: c(primaryBright, other.primaryBright), primaryDeep: c(primaryDeep, other.primaryDeep),
      accentGlow: c(accentGlow, other.accentGlow), success: c(success, other.success),
      warning: c(warning, other.warning), danger: c(danger, other.danger), purple: c(purple, other.purple),
      info: c(info, other.info), textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary), textMuted: c(textMuted, other.textMuted),
      heroGradient: [c(heroGradient.first, other.heroGradient.first), c(heroGradient.last, other.heroGradient.last)],
      successSoft: c(successSoft, other.successSoft), dangerSoft: c(dangerSoft, other.dangerSoft),
      purpleSoft: c(purpleSoft, other.purpleSoft));
  }
}


/// تم مستقل فرم‌ها؛ از تم کلی برنامه جدا ذخیره و اعمال می‌شود.
@immutable
class AppFormTheme {
  const AppFormTheme({required this.id, required this.label, required this.description,
    required this.accent, required this.soft});
  final String id, label, description;
  final Color accent, soft;

  static const pastelPink = AppFormTheme(id: 'pastel_pink', label: 'مشکی و لیمویی',
    description: 'صورتی ملایم با تأکید رز', accent: Color(0xFF9DBE3F), soft: Color(0xFFEFF6D8));
  static const creamBrown = AppFormTheme(id: 'cream_brown', label: 'مشکی و لیمویی',
    description: 'قهوه‌ای گرم و کرم روشن', accent: Color(0xFF9DBE3F), soft: Color(0xFFEFF6D8));
  static const white = AppFormTheme(id: 'white', label: 'مشکی و لیمویی',
    description: 'خاکستری و آبی ملایم', accent: Color(0xFF9DBE3F), soft: Color(0xFFEFF6D8));
  static const purple = AppFormTheme(id: 'purple', label: 'مشکی و لیمویی',
    description: 'بنفش شاخص و روشن', accent: Color(0xFF9DBE3F), soft: Color(0xFFEFF6D8));
  static const List<AppFormTheme> all = [pastelPink, creamBrown, white, purple];
  static AppFormTheme byId(String id) =>
      all.firstWhere((theme) => theme.id == id, orElse: () => pastelPink);
}

extension PaletteContext on BuildContext {
  AppPalette get pal => Theme.of(this).extension<AppPalette>() ?? AppPalette.pastelPink;
}
