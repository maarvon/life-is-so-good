import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The palette behind the calm friendly-flat redesign.
///
/// A soft-pink canvas with a white surface ladder carries the app; depth
/// comes from hairline borders and soft shadows, not colour. A single vivid
/// [accent] (a deep rose by default) is
/// the only loud colour and is user-overridable via the accent picker / Material
/// You. The macro trio (carbs gold, fat coral, protein mauve) stays fixed so the
/// dashboard always reads the same, whatever accent is chosen.
class AppPalette {
  final Brightness brightness;
  final Color canvas; // scaffold background
  final Color surface; // cards / sheets
  final Color surfaceMuted; // secondary fills, track backgrounds
  final Color border; // hairline outline
  final Color shadow; // soft shadow colour
  final Color accent; // the one vivid colour (overridable)
  final Color onAccent;
  final Color carbsColor;
  final Color fatColor;
  final Color proteinColor;
  final Color textStrong;
  final Color textMuted;

  const AppPalette({
    required this.brightness,
    required this.canvas,
    required this.surface,
    required this.surfaceMuted,
    required this.border,
    required this.shadow,
    required this.accent,
    required this.onAccent,
    required this.carbsColor,
    required this.fatColor,
    required this.proteinColor,
    required this.textStrong,
    required this.textMuted,
  });

  Color get carbs => carbsColor;
  Color get fat => fatColor;
  Color get protein => proteinColor;

  bool get _isBrand => accent == light.accent || accent == dark.accent;

  /// Large filled controls. The brand look fills them with soft pink, which
  /// is too light to be read as text, so [accent] keeps that role. An accent
  /// the user picked is used as it is.
  Color get fill => _isBrand ? const Color(0xFFF6BFCF) : accent;
  Color get onFill => _isBrand ? const Color(0xFF4A1629) : onAccent;

  /// The gold touch, kept for the one main action of a screen.
  Color get highlight => _isBrand ? const Color(0xFFE3BC5B) : accent;
  Color get onHighlight => _isBrand ? const Color(0xFF3A2A08) : onAccent;

  static const light = AppPalette(
    brightness: Brightness.light,
    canvas: Color(0xFFFFF7F9),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFFBEAF0),
    border: Color(0xFFF2D8E1),
    shadow: Color(0x14803A55),
    // A deep rose: the soft pinks of the canvas and fills are too light for
    // white text, and this clears WCAG AA both as a fill and as text.
    accent: Color(0xFFB23A66),
    onAccent: Color(0xFFFFFFFF),
    carbsColor: Color(0xFF9A6E0C),
    fatColor: Color(0xFFD05536),
    proteinColor: Color(0xFF7A5BA6),
    textStrong: Color(0xFF33242A),
    textMuted: Color(0xFF75616A),
  );

  static const dark = AppPalette(
    brightness: Brightness.dark,
    canvas: Color(0xFF1C1619),
    surface: Color(0xFF282023),
    surfaceMuted: Color(0xFF35292E),
    border: Color(0xFF433439),
    shadow: Color(0x33000000),
    accent: Color(0xFFF3A7BF),
    onAccent: Color(0xFF3B0D20),
    carbsColor: Color(0xFFE8C468),
    fatColor: Color(0xFFFF937B),
    proteinColor: Color(0xFFC9ADEA),
    textStrong: Color(0xFFF3E8EC),
    textMuted: Color(0xFFB5A2A9),
  );

  /// Returns a copy with the accent swapped for [newAccent] (accent picker or a
  /// harmonized Material You primary). The neutral canvas, surfaces and macro
  /// colours are untouched, so only the one vivid role follows the user.
  /// The text colour on the accent comes from [readableOn].
  AppPalette withAccent(Color newAccent) {
    final onNew = readableOn(newAccent);
    return AppPalette(
      brightness: brightness,
      canvas: canvas,
      surface: surface,
      surfaceMuted: surfaceMuted,
      border: border,
      shadow: shadow,
      accent: newAccent,
      onAccent: onNew,
      carbsColor: carbsColor,
      fatColor: fatColor,
      proteinColor: proteinColor,
      textStrong: textStrong,
      textMuted: textMuted,
    );
  }

  /// The text or icon colour for content drawn on [background]: whichever of
  /// white or the warm dark ink gives the higher WCAG contrast ratio. When
  /// neither reaches AA (4.5:1), as on red, teal, blue and pink, pure black
  /// replaces the ink: white or black always reaches at least 4.58:1.
  static Color readableOn(Color background) {
    const darkInk = Color(0xFF20201C);
    const black = Color(0xFF000000);
    final white = _contrastRatio(Colors.white, background);
    final ink = _contrastRatio(darkInk, background);
    if (math.max(white, ink) >= 4.5) {
      return white >= ink ? Colors.white : darkInk;
    }
    return white >= _contrastRatio(black, background) ? Colors.white : black;
  }

  /// WCAG 2.x contrast ratio between two opaque colours.
  static double _contrastRatio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return la > lb ? (la + 0.05) / (lb + 0.05) : (lb + 0.05) / (la + 0.05);
  }

  ColorScheme get colorScheme => ColorScheme(
        brightness: brightness,
        primary: accent,
        onPrimary: onAccent,
        primaryContainer: fill,
        onPrimaryContainer: onFill,
        secondary: proteinColor,
        onSecondary: onAccent,
        secondaryContainer: surfaceMuted,
        onSecondaryContainer: textStrong,
        tertiary: carbsColor,
        onTertiary: onAccent,
        tertiaryContainer: surfaceMuted,
        onTertiaryContainer: textStrong,
        error: brightness == Brightness.light ? const Color(0xFFC4453A) : const Color(0xFFFFB4AB),
        onError: brightness == Brightness.light ? Colors.white : const Color(0xFF690005),
        surface: surface,
        onSurface: textStrong,
        surfaceContainerLowest: canvas,
        surfaceContainerLow: canvas,
        surfaceContainer: surfaceMuted,
        surfaceContainerHigh: surfaceMuted,
        surfaceContainerHighest: surfaceMuted,
        onSurfaceVariant: textMuted,
        outline: border,
        outlineVariant: border,
        surfaceTint: Colors.transparent,
        shadow: shadow,
      );
}
