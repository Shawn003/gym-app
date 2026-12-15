import 'package:flutter/material.dart';

import 'tokens.dart';

/// Material 3 theme built on the design tokens. Dark is tuned to be the
/// default gym look (near-black, high-contrast numbers); light is a full
/// equal, not an afterthought.
class AppTheme {
  const AppTheme._();

  static const Color _seed = Color(0xFF3D7BFF);

  static ThemeData get dark => _build(Brightness.dark);
  static ThemeData get light => _build(Brightness.light);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    var scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    if (isDark) {
      // Deeper, more neutral surfaces than the seeded defaults.
      scheme = scheme.copyWith(
        surface: const Color(0xFF0E1116),
        surfaceContainerLowest: const Color(0xFF0B0D11),
        surfaceContainerLow: const Color(0xFF13171D),
        surfaceContainer: const Color(0xFF171B22),
        surfaceContainerHigh: const Color(0xFF1D222A),
        surfaceContainerHighest: const Color(0xFF242A33),
        primary: const Color(0xFF6B9BFF),
        onPrimary: const Color(0xFF00225E),
      );
    }

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
    );
    final text = _textTheme(base.textTheme);

    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: text,
      extensions: [isDark ? StatusColors.dark : StatusColors.light],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        color: isDark ? scheme.surfaceContainer : scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.l),
          side: isDark
              ? BorderSide.none
              : BorderSide(color: scheme.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          // Tall, but not forced full-width: lists/stretched columns still fill
          // the row, while dialog actions size to their label.
          minimumSize: const Size(64, Tap.button),
          textStyle: text.titleSmall,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.m),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, Tap.min),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.m),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? scheme.surfaceContainerHigh
            : scheme.surfaceContainerLowest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.m),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.m),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.s),
        ),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: isDark
            ? scheme.surfaceContainerLow
            : scheme.surfaceContainerLowest,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll(text.labelMedium),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: Space.page),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.5),
        space: 1,
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }

  static TextTheme _textTheme(TextTheme t) {
    // Tabular figures keep numbers from jiggling as they change.
    const tabular = [FontFeature.tabularFigures()];
    return t.copyWith(
      displaySmall: t.displaySmall?.copyWith(
          fontWeight: FontWeight.w700, fontFeatures: tabular),
      headlineMedium: t.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700, fontFeatures: tabular),
      headlineSmall: t.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700, fontFeatures: tabular),
      titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      titleSmall: t.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      bodyLarge: t.bodyLarge?.copyWith(fontFeatures: tabular),
    );
  }
}

/// Semantic colours for coaching feedback: on track / watch out / problem.
@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors({required this.good, required this.warn, required this.bad});

  final Color good;
  final Color warn;
  final Color bad;

  static const dark = StatusColors(
    good: Color(0xFF4ADE80),
    warn: Color(0xFFFBBF24),
    bad: Color(0xFFF87171),
  );
  static const light = StatusColors(
    good: Color(0xFF15803D),
    warn: Color(0xFFB45309),
    bad: Color(0xFFB91C1C),
  );

  static StatusColors of(BuildContext context) =>
      Theme.of(context).extension<StatusColors>() ?? dark;

  @override
  StatusColors copyWith({Color? good, Color? warn, Color? bad}) => StatusColors(
        good: good ?? this.good,
        warn: warn ?? this.warn,
        bad: bad ?? this.bad,
      );

  @override
  StatusColors lerp(StatusColors? other, double t) {
    if (other == null) return this;
    return StatusColors(
      good: Color.lerp(good, other.good, t)!,
      warn: Color.lerp(warn, other.warn, t)!,
      bad: Color.lerp(bad, other.bad, t)!,
    );
  }
}
