import 'package:flutter/material.dart';

import '../design/tokens.dart';

/// Light and dark themes, after the design templates in check/design_templates.
///
/// Light, "sea glass": a mint-to-ocean gradient behind the header, white
/// cards with a soft shadow on a pale blue-grey ground.
/// Dark, "midnight": near-black ground, charcoal cards, one pastel periwinkle
/// for what matters (selection, important tasks, the main action).
/// Type is the platform's system font, large and light for titles.
abstract class AppTheme {
  static const _seedColor = Color(0xFF2B7A8F);

  static ThemeData light() => _buildTheme(
        ColorScheme.fromSeed(
          seedColor: _seedColor,
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        ).copyWith(
          primary: const Color(0xFF2B7A8F),
          onPrimary: const Color(0xFFFFFFFF),
          primaryContainer: const Color(0xFFD5ECEE),
          onPrimaryContainer: const Color(0xFF0D3440),
          error: const Color(0xFFD70015),
          surface: const Color(0xFFEDF1F3),
          onSurface: const Color(0xFF1C2A31),
          onSurfaceVariant: const Color(0xFF64747D),
          surfaceContainerLowest: const Color(0xFFFFFFFF),
          surfaceContainerLow: const Color(0xFFFFFFFF),
          surfaceContainer: const Color(0xFFE6ECEF),
          surfaceContainerHigh: const Color(0xFFE1E8EB),
          surfaceContainerHighest: const Color(0xFFD7E0E4),
          outline: const Color(0xFF8E9DA5),
          outlineVariant: const Color(0xFFDDE4E8),
        ),
        card: const Color(0xFFFFFFFF),
        palette: AppPalette.light,
      );

  static ThemeData dark() => _buildTheme(
        ColorScheme.fromSeed(
          seedColor: const Color(0xFFB9CCF6),
          brightness: Brightness.dark,
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        ).copyWith(
          primary: const Color(0xFFB9CCF6),
          onPrimary: const Color(0xFF12161F),
          primaryContainer: const Color(0xFF2F3850),
          onPrimaryContainer: const Color(0xFFDCE6FD),
          error: const Color(0xFFFF6961),
          surface: const Color(0xFF161618),
          onSurface: const Color(0xFFF4F4F6),
          onSurfaceVariant: const Color(0xFFA3A3AA),
          surfaceContainerLowest: const Color(0xFF111113),
          surfaceContainerLow: const Color(0xFF232325),
          surfaceContainer: const Color(0xFF28282A),
          surfaceContainerHigh: const Color(0xFF2E2E31),
          surfaceContainerHighest: const Color(0xFF39393C),
          outline: const Color(0xFF7C7C84),
          outlineVariant: const Color(0xFF38383B),
        ),
        card: const Color(0xFF232325),
        palette: AppPalette.dark,
      );

  /// Tight leading and negative tracking for large text, looser for small.
  static TextTheme _type(TextTheme base, ColorScheme scheme) {
    TextStyle? t(
      TextStyle? s, {
      required double size,
      required double tracking,
      required double height,
      FontWeight? weight,
    }) =>
        s?.copyWith(
          fontSize: size,
          letterSpacing: tracking,
          height: height,
          fontWeight: weight,
        );

    return base
        .copyWith(
          displayLarge: t(base.displayLarge,
              size: 57, tracking: -1.2, height: 1.05, weight: FontWeight.w700),
          displayMedium: t(base.displayMedium,
              size: 45, tracking: -0.9, height: 1.07, weight: FontWeight.w700),
          displaySmall: t(base.displaySmall,
              size: 40, tracking: -1.2, height: 1.05, weight: FontWeight.w400),
          headlineLarge: t(base.headlineLarge,
              size: 32, tracking: -0.6, height: 1.12, weight: FontWeight.w700),
          headlineMedium: t(base.headlineMedium,
              size: 28, tracking: -0.5, height: 1.15, weight: FontWeight.w700),
          headlineSmall: t(base.headlineSmall,
              size: 24, tracking: -0.4, height: 1.2, weight: FontWeight.w700),
          titleLarge: t(base.titleLarge,
              size: 22, tracking: -0.35, height: 1.2, weight: FontWeight.w700),
          titleMedium: t(base.titleMedium,
              size: 16, tracking: -0.1, height: 1.3, weight: FontWeight.w600),
          titleSmall: t(base.titleSmall,
              size: 14, tracking: 0, height: 1.3, weight: FontWeight.w600),
          bodyLarge: t(base.bodyLarge, size: 16, tracking: 0, height: 1.45),
          bodyMedium: t(base.bodyMedium, size: 14, tracking: 0.1, height: 1.45),
          bodySmall: t(base.bodySmall, size: 12, tracking: 0.2, height: 1.4),
          labelLarge: t(base.labelLarge,
              size: 14, tracking: 0.1, height: 1.3, weight: FontWeight.w600),
          labelMedium: t(base.labelMedium,
              size: 12, tracking: 0.2, height: 1.3, weight: FontWeight.w600),
          labelSmall: t(base.labelSmall,
              size: 11, tracking: 0.3, height: 1.3, weight: FontWeight.w600),
        )
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
  }

  static ThemeData _buildTheme(
    ColorScheme scheme, {
    required Color card,
    required AppPalette palette,
  }) {
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final textTheme = _type(base.textTheme, scheme);
    final radius12 = BorderRadius.circular(Radii.control - 2);
    final radius14 = BorderRadius.circular(Radii.control);
    final dark = scheme.brightness == Brightness.dark;

    return base.copyWith(
      extensions: [palette],
      textTheme: textTheme,
      scaffoldBackgroundColor: scheme.surface,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.card),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 2,
        highlightElevation: 2,
        shape: const CircleBorder(),
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: radius14),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: radius14),
          side: BorderSide(color: scheme.outlineVariant),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: radius12),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHigh,
        border: OutlineInputBorder(
          borderRadius: radius14,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius14,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius14,
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: radius12),
        side: BorderSide(color: scheme.outlineVariant),
        labelStyle: textTheme.labelMedium,
      ),
      dividerTheme: DividerThemeData(
        color: palette.separator,
        thickness: 0.5,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: radius12),
        titleTextStyle: textTheme.bodyLarge,
        subtitleTextStyle:
            textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
      popupMenuTheme: PopupMenuThemeData(
        elevation: 6,
        color: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: radius14),
        textStyle: textTheme.bodyMedium,
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          elevation: const WidgetStatePropertyAll(6),
          backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerLow),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: radius14),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: Colors.black.withValues(alpha: dark ? 0.6 : 0.32),
        showDragHandle: true,
        dragHandleColor: scheme.outline.withValues(alpha: 0.5),
        dragHandleSize: const Size(36, 5),
        shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(Radii.sheet)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: radius14),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: scheme.primary,
          selectedForegroundColor: scheme.onPrimary,
          side: BorderSide(color: scheme.outlineVariant),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: radius12),
        ),
      ),
      switchTheme: SwitchThemeData(
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.transparent
              : scheme.outline.withValues(alpha: 0.6),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(Radii.chip),
        ),
        textStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: Colors.transparent,
      ),
    );
  }
}
