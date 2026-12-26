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
  static const double control = 10;
  static const double card = 12;
  static const double sheet = 20;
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
    required this.teal,
    required this.blue,
    required this.indigo,
    required this.purple,
    required this.pink,
    required this.brown,
    required this.gray,
    required this.separator,
    required this.bar,
    required this.progress,
  });

  final Color red;
  final Color orange;
  final Color yellow;
  final Color green;
  final Color teal;
  final Color blue;
  final Color indigo;
  final Color purple;
  final Color pink;
  final Color brown;
  final Color gray;

  /// Hairline between grouped rows and around floating surfaces.
  final Color separator;

  /// The tab bar at the bottom.
  final Color bar;

  /// The fill of a completed share, such as the progress of a project.
  final Color progress;

  static const light = AppPalette(
    red: Color(0xFFC6403B),
    orange: Color(0xFFC93400),
    yellow: Color(0xFF9A5B00),
    green: Color(0xFF248A3D),
    teal: Color(0xFF0071A4),
    blue: Color(0xFF2D70C4),
    indigo: Color(0xFF3634A3),
    purple: Color(0xFF8944AB),
    pink: Color(0xFFD30F45),
    brown: Color(0xFF7F6545),
    gray: Color(0xFF6C6C70),
    separator: Color(0x333C3C43),
    bar: Color(0xFFF9F9FB),
    progress: Color(0xFF34C759),
  );

  static const dark = AppPalette(
    red: Color(0xFFFF6961),
    orange: Color(0xFFFFB340),
    yellow: Color(0xFFFFD426),
    green: Color(0xFF30DB5B),
    teal: Color(0xFF5DE6FF),
    blue: Color(0xFF409CFF),
    indigo: Color(0xFF7D7AFF),
    purple: Color(0xFFDA8FFF),
    pink: Color(0xFFFF6482),
    brown: Color(0xFFB59469),
    gray: Color(0xFFAEAEB2),
    separator: Color(0x66545458),
    bar: Color(0xFF161618),
    progress: Color(0xFF30D158),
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
      teal: l(teal, other.teal),
      blue: l(blue, other.blue),
      indigo: l(indigo, other.indigo),
      purple: l(purple, other.purple),
      pink: l(pink, other.pink),
      brown: l(brown, other.brown),
      gray: l(gray, other.gray),
      separator: l(separator, other.separator),
      bar: l(bar, other.bar),
      progress: l(progress, other.progress),
    );
  }
}

extension AppPaletteX on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}
