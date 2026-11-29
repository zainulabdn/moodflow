import 'package:flutter/material.dart';

/// Design tokens from SPEC.md section 3.
abstract final class AppColors {
  static const bg = Color(0xFFFFFFFF);
  static const surface = Color(0xFFF4F4FA);
  static const ink = Color(0xFF14142B);
  static const primary = Color(0xFF6C5CE7);
  static const coral = Color(0xFFF0876B);
  static const sun = Color(0xFFF5D547);
  static const badge = Color(0xFFFF8A3D);
  static const muted = Color(0xFF9A9AB0);
}

abstract final class AppRadius {
  static const card = 24.0;
  static const tile = 20.0;
  static const pill = 999.0;
  static const sheet = 32.0;
}

abstract final class AppSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
}

/// Bottom space every tab screen leaves free so content clears the
/// floating nav bar.
const double kNavClearance = 124;

/// Colours that change between light and dark mode. Brand and mood colours
/// stay the same in both, so they live in [AppColors] and `MoodType`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.bg,
    required this.surface,
    required this.text,
    required this.muted,
    required this.card,
    required this.onCard,
    required this.sheet,
    required this.shadow,
  });

  /// Main background.
  final Color bg;

  /// Cards and tiles.
  final Color surface;

  /// Primary text.
  final Color text;

  /// Secondary text and labels.
  final Color muted;

  /// Dark cards and the nav bar (ink in light mode).
  final Color card;

  /// Text on [card].
  final Color onCard;

  /// Bottom sheet body.
  final Color sheet;

  /// Soft shadow colour (8% ink in light mode).
  final Color shadow;

  static const light = AppPalette(
    bg: AppColors.bg,
    surface: AppColors.surface,
    text: AppColors.ink,
    muted: AppColors.muted,
    card: AppColors.ink,
    onCard: Color(0xFFFFFFFF),
    sheet: Color(0xFFFFFFFF),
    shadow: Color(0x1414142B),
  );

  static const dark = AppPalette(
    bg: Color(0xFF0D0D1A),
    surface: Color(0xFF1B1B31),
    text: Color(0xFFF4F4FA),
    muted: Color(0xFF8E8EA8),
    card: Color(0xFF26264A),
    onCard: Color(0xFFFFFFFF),
    sheet: Color(0xFF17172B),
    shadow: Color(0x52000000),
  );

  /// The only shadow style in the app: blur 24, y 8.
  List<BoxShadow> get softShadow => [
    BoxShadow(color: shadow, blurRadius: 24, offset: const Offset(0, 8)),
  ];

  @override
  AppPalette copyWith({
    Color? bg,
    Color? surface,
    Color? text,
    Color? muted,
    Color? card,
    Color? onCard,
    Color? sheet,
    Color? shadow,
  }) {
    return AppPalette(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      card: card ?? this.card,
      onCard: onCard ?? this.onCard,
      sheet: sheet ?? this.sheet,
      shadow: shadow ?? this.shadow,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      card: Color.lerp(card, other.card, t)!,
      onCard: Color.lerp(onCard, other.onCard, t)!,
      sheet: Color.lerp(sheet, other.sheet, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
    );
  }
}

extension PaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}
