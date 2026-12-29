import 'package:flutter/material.dart';

abstract final class AtryumTypography {
  static const family = 'InstrumentSans';

  static const _increase = .08;
  static double _scale(double size, [double share = 1]) =>
      size * (1 + _increase * share);

  static double _size(double base, double factor) =>
      base <= 12 ? base : (base * factor).clamp(12.0, base);

  static TextStyle _style(
    double size,
    FontWeight weight,
    double height,
    double tracking,
  ) => TextStyle(
    fontFamily: family,
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: tracking,
    fontVariations: [FontVariation.weight(weight.value.toDouble())],
  );
  static TextStyle heading(double base, {bool heavy = false}) {
    final size = base <= 21 ? _scale(_size(base, .75), .8) : _size(base, .75);
    return _style(
      size,
      heavy ? FontWeight.w600 : FontWeight.w500,
      1.24,
      -size * .005,
    );
  }

  static TextStyle get sectionTitle => heading(26, heavy: true);
  static TextStyle get screenTitle =>
      _style(20.8, FontWeight.w600, 1.20, -.208);
  static TextStyle eventTitle(double base) =>
      _style(_scale(base * .85, .75), FontWeight.w600, 1.20, -base * .01);
  static TextStyle body(double base) =>
      _style(_scale(_size(base, .90)), FontWeight.w400, 1.46, .035);
  static TextStyle reading(double base, {bool emphasized = false}) => _style(
    _scale(_size(base, .90) * 1.06),
    emphasized ? FontWeight.w500 : FontWeight.w400,
    1.5,
    .035,
  );
  static TextStyle control(double base) =>
      _style(_scale(_size(base, .90), .75), FontWeight.w500, 1.18, .03);
  static TextStyle filter(double base) =>
      _style(_scale(_size(base, .875), .65), FontWeight.w500, 1.18, .06);
  static TextStyle get navigation =>
      _style(_scale(10.8, .65), FontWeight.w500, 1.18, .06);
  static TextStyle numeric(BuildContext context, TextStyle? base) =>
      (base ?? Theme.of(context).textTheme.bodyMedium!)
          .copyWith(
            fontWeight: FontWeight.w500,
            fontVariations: const [FontVariation.weight(500)],
            fontFeatures: const [FontFeature.tabularFigures()],
          )
          .forScreen(context, weight: FontWeight.w500);
}

/// Applies the editorial typography to a screen while preserving its theme's
/// colors and component geometry.
abstract final class AtryumEditorialTypography {
  static const family = 'Archivo';

  static Widget scope(BuildContext context, WidgetBuilder builder) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    TextStyle? style(TextStyle? base, FontWeight weight) =>
        base == null ? null : _archivo(base, weight);
    ButtonStyle? button(ButtonStyle? base) => base?.copyWith(
      textStyle: WidgetStateProperty.resolveWith(
        (states) => style(base.textStyle?.resolve(states), FontWeight.w500),
      ),
    );
    final input = theme.inputDecorationTheme;
    final appBar = theme.appBarTheme;
    final chips = theme.chipTheme;
    final tiles = theme.listTileTheme;
    return Theme(
      data: theme.copyWith(
        textTheme: TextTheme(
          displayLarge: style(text.displayLarge, FontWeight.w700),
          displayMedium: style(text.displayMedium, FontWeight.w700),
          displaySmall: style(text.displaySmall, FontWeight.w700),
          headlineLarge: style(text.headlineLarge, FontWeight.w700),
          headlineMedium: style(text.headlineMedium, FontWeight.w700),
          headlineSmall: style(text.headlineSmall, FontWeight.w700),
          titleLarge: style(text.titleLarge, FontWeight.w700),
          titleMedium: style(text.titleMedium, FontWeight.w500),
          titleSmall: style(text.titleSmall, FontWeight.w500),
          bodyLarge: style(text.bodyLarge, FontWeight.w400),
          bodyMedium: style(text.bodyMedium, FontWeight.w400),
          bodySmall: style(text.bodySmall, FontWeight.w400),
          labelLarge: style(text.labelLarge, FontWeight.w500),
          labelMedium: style(text.labelMedium, FontWeight.w500),
          labelSmall: style(text.labelSmall, FontWeight.w500),
        ),
        appBarTheme: appBar.copyWith(
          titleTextStyle: style(appBar.titleTextStyle, FontWeight.w700),
        ),
        inputDecorationTheme: input.copyWith(
          hintStyle: style(input.hintStyle, FontWeight.w400),
          labelStyle: style(input.labelStyle, FontWeight.w400),
        ),
        chipTheme: chips.copyWith(
          labelStyle: style(chips.labelStyle, FontWeight.w500),
        ),
        listTileTheme: tiles.copyWith(
          titleTextStyle: style(tiles.titleTextStyle, FontWeight.w500),
          subtitleTextStyle: style(tiles.subtitleTextStyle, FontWeight.w400),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: button(theme.filledButtonTheme.style),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: button(theme.elevatedButtonTheme.style),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: button(theme.outlinedButtonTheme.style),
        ),
        textButtonTheme: TextButtonThemeData(
          style: button(theme.textButtonTheme.style),
        ),
      ),
      child: Builder(builder: builder),
    );
  }

  static TextStyle _archivo(TextStyle base, FontWeight weight) => base.copyWith(
    fontFamily: family,
    fontStyle: FontStyle.normal,
    fontWeight: weight,
    height: (base.height ?? 1.24).clamp(1.15, 1.32),
    letterSpacing: weight == FontWeight.w700 ? -.24 : -.10,
    fontVariations: [FontVariation.weight(weight.value.toDouble())],
  );
}

extension AtryumScreenTextStyle on TextStyle {
  TextStyle forScreen(BuildContext context, {FontWeight? weight}) {
    if (Theme.of(context).textTheme.bodyMedium?.fontFamily !=
        AtryumEditorialTypography.family) {
      return this;
    }
    return AtryumEditorialTypography._archivo(
      this,
      weight ?? fontWeight ?? FontWeight.w400,
    );
  }
}
