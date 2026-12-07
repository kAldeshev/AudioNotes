import 'package:flutter/material.dart';

/// Light and dark themes. Grouped surfaces in the Apple manner: content sits
/// on plain cards over a slightly tinted background, without outlines or
/// shadows; hierarchy comes from weight, size and spacing. Type is the
/// platform's system font with tracking set per size.
abstract class AppTheme {
  /// AudioNotes iris: a clear, calm blue.
  static const _seedColor = Color(0xFF4A63E7);

  static ThemeData light() => _buildTheme(
        ColorScheme.fromSeed(
          seedColor: _seedColor,
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        ).copyWith(
          surface: const Color(0xFFF4F5F9),
          surfaceContainerLowest: const Color(0xFFFFFFFF),
          surfaceContainerLow: const Color(0xFFFFFFFF),
          surfaceContainer: const Color(0xFFEDEEF3),
          surfaceContainerHigh: const Color(0xFFE7E8EE),
          surfaceContainerHighest: const Color(0xFFE1E2E9),
          outlineVariant: const Color(0xFFD9DBE3),
        ),
        card: const Color(0xFFFFFFFF),
      );

  static ThemeData dark() => _buildTheme(
        ColorScheme.fromSeed(
          seedColor: _seedColor,
          brightness: Brightness.dark,
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        ).copyWith(
          surface: const Color(0xFF0E0F12),
          surfaceContainerLowest: const Color(0xFF0A0B0D),
          surfaceContainerLow: const Color(0xFF17181C),
          surfaceContainer: const Color(0xFF1C1D22),
          surfaceContainerHigh: const Color(0xFF232429),
          surfaceContainerHighest: const Color(0xFF2B2C32),
          outlineVariant: const Color(0xFF34363D),
        ),
        card: const Color(0xFF1A1B20),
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
              size: 36, tracking: -0.7, height: 1.1, weight: FontWeight.w700),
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

  static ThemeData _buildTheme(ColorScheme scheme, {required Color card}) {
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final textTheme = _type(base.textTheme, scheme);
    final radius12 = BorderRadius.circular(12);
    final radius14 = BorderRadius.circular(14);

    return base.copyWith(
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
        color: scheme.outlineVariant.withValues(alpha: 0.7),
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
        modalBarrierColor: Colors.black.withValues(alpha: 0.32),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: radius14),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: Colors.transparent,
      ),
    );
  }
}
