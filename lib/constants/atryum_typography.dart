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
      (base ?? Theme.of(context).textTheme.bodyMedium!).copyWith(
        fontFamily: family,
        fontWeight: FontWeight.w500,
        fontVariations: const [FontVariation.weight(500)],
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}
