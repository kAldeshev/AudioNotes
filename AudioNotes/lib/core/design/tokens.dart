import 'package:flutter/material.dart';

import '../../features/tasks/domain/entities/priority.dart';
import '../../features/tasks/domain/entities/task_category.dart';

/// Spacing on a 4-point grid.
abstract final class Space {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Corner radii: bigger surfaces get rounder corners.
abstract final class Radii {
  static const double chip = 8;
  static const double control = 14;
  static const double card = 22;
  static const double sheet = 28;
}

/// Colours with a meaning, tuned separately for light and dark so that
/// text keeps a 4.5:1 contrast on cards in both. Values follow Apple's
/// accessible system colours.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.red,
    required this.orange,
    required this.yellow,
    required this.green,
    required this.mint,
    required this.teal,
    required this.blue,
    required this.indigo,
    required this.purple,
    required this.pink,
    required this.brown,
    required this.gray,
    required this.voice,
    required this.onVoice,
    required this.separator,
    required this.chrome,
    required this.highlight,
    required this.onHighlight,
    required this.pillStrong,
    required this.onPillStrong,
    required this.pillSoft,
    required this.onPillSoft,
    required this.cardShadow,
    required this.gradientStart,
    required this.gradientEnd,
  });

  final Color red;
  final Color orange;
  final Color yellow;
  final Color green;
  final Color mint;
  final Color teal;
  final Color blue;
  final Color indigo;
  final Color purple;
  final Color pink;
  final Color brown;
  final Color gray;

  /// The record button: warm, so it stands apart from everything else.
  final Color voice;
  final Color onVoice;

  /// Hairline between grouped rows and around floating surfaces.
  final Color separator;

  /// Translucent material behind floating controls.
  final Color chrome;

  /// Fill of an important card (open high-priority task) and its text.
  final Color highlight;
  final Color onHighlight;

  /// Tags: the strong one (inverted) and the quiet one.
  final Color pillStrong;
  final Color onPillStrong;
  final Color pillSoft;
  final Color onPillSoft;

  final Color cardShadow;

  /// The sea-glass gradient behind the header and the voice screen.
  final Color gradientStart;
  final Color gradientEnd;

  LinearGradient get gradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [gradientStart, gradientEnd],
      );

  static const light = AppPalette(
    red: Color(0xFFD70015),
    orange: Color(0xFFC93400),
    yellow: Color(0xFF9A5B00),
    green: Color(0xFF248A3D),
    mint: Color(0xFF0C817B),
    teal: Color(0xFF0071A4),
    blue: Color(0xFF0040DD),
    indigo: Color(0xFF3634A3),
    purple: Color(0xFF8944AB),
    pink: Color(0xFFD30F45),
    brown: Color(0xFF7F6545),
    gray: Color(0xFF6C6C70),
    voice: Color(0xFFE39B2E),
    onVoice: Color(0xFFFFFFFF),
    separator: Color(0x1F3C3C43),
    chrome: Color(0xD9FFFFFF),
    highlight: Color(0xFFD9EFEC),
    onHighlight: Color(0xFF0F3138),
    pillStrong: Color(0xFF1C2A31),
    onPillStrong: Color(0xFFFFFFFF),
    pillSoft: Color(0xFFEEF2F4),
    onPillSoft: Color(0xFF3F4F57),
    cardShadow: Color(0x2E1E4A5A),
    gradientStart: Color(0xFF8FD3C6),
    gradientEnd: Color(0xFF4886AC),
  );

  static const dark = AppPalette(
    red: Color(0xFFFF6961),
    orange: Color(0xFFFFB340),
    yellow: Color(0xFFFFD426),
    green: Color(0xFF30DB5B),
    mint: Color(0xFF66D4CF),
    teal: Color(0xFF5DE6FF),
    blue: Color(0xFF409CFF),
    indigo: Color(0xFF7D7AFF),
    purple: Color(0xFFDA8FFF),
    pink: Color(0xFFFF6482),
    brown: Color(0xFFB59469),
    gray: Color(0xFFAEAEB2),
    voice: Color(0xFFF0B04A),
    onVoice: Color(0xFFFFFFFF),
    separator: Color(0x3D8E8E93),
    chrome: Color(0xE02A2A2D),
    highlight: Color(0xFFB9CCF6),
    onHighlight: Color(0xFF12161F),
    pillStrong: Color(0xFFFFFFFF),
    onPillStrong: Color(0xFF111114),
    pillSoft: Color(0xFF38383C),
    onPillSoft: Color(0xFFE4E4E8),
    cardShadow: Color(0x00000000),
    gradientStart: Color(0xFF3A4E73),
    gradientEnd: Color(0xFF1C2230),
  );

  Color priority(TaskPriority p) => switch (p) {
        TaskPriority.high => red,
        TaskPriority.medium => orange,
        TaskPriority.low => green,
        TaskPriority.none => gray,
      };

  Color category(TaskCategory c) => switch (c) {
        TaskCategory.shopping => green,
        TaskCategory.work => blue,
        TaskCategory.personal => purple,
        TaskCategory.health => red,
        TaskCategory.finance => orange,
        TaskCategory.home => brown,
        TaskCategory.family => pink,
        TaskCategory.travel => indigo,
        TaskCategory.education => teal,
        TaskCategory.other => gray,
      };

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      red: l(red, other.red),
      orange: l(orange, other.orange),
      yellow: l(yellow, other.yellow),
      green: l(green, other.green),
      mint: l(mint, other.mint),
      teal: l(teal, other.teal),
      blue: l(blue, other.blue),
      indigo: l(indigo, other.indigo),
      purple: l(purple, other.purple),
      pink: l(pink, other.pink),
      brown: l(brown, other.brown),
      gray: l(gray, other.gray),
      voice: l(voice, other.voice),
      onVoice: l(onVoice, other.onVoice),
      separator: l(separator, other.separator),
      chrome: l(chrome, other.chrome),
      highlight: l(highlight, other.highlight),
      onHighlight: l(onHighlight, other.onHighlight),
      pillStrong: l(pillStrong, other.pillStrong),
      onPillStrong: l(onPillStrong, other.onPillStrong),
      pillSoft: l(pillSoft, other.pillSoft),
      onPillSoft: l(onPillSoft, other.onPillSoft),
      cardShadow: l(cardShadow, other.cardShadow),
      gradientStart: l(gradientStart, other.gradientStart),
      gradientEnd: l(gradientEnd, other.gradientEnd),
    );
  }
}

extension AppPaletteX on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}
