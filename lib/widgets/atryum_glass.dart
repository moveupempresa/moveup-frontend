import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../constants/atryum_style.dart';

/// Liquid Glass for ATRYUM controls. The existing widgets still own their
/// layout, interaction and accessibility states.
class AtryumGlass {
  AtryumGlass(this.context)
    : style = AtryumStyle(context),
      highContrast = MediaQuery.highContrastOf(context);

  final BuildContext context;
  final AtryumStyle style;
  final bool highContrast;

  Color get _neutral =>
      style.dark ? const Color(0x27282828) : const Color(0x2effffff);

  Color get _blue => Color.lerp(
    AtryumStyle.blue,
    Colors.black,
    .16,
  )!.withValues(alpha: style.dark ? .73 : .83);

  Color get _edge => highContrast
      ? style.stroke
      : style.dark
      ? const Color(0x493e4750)
      : const Color(0x493b434a);

  ShapeDecoration surface({
    bool selected = false,
    double borderWidth = 1,
    bool floatingBase = false,
    bool insideTrack = false,
  }) {
    final clear = insideTrack && !selected && !highContrast;
    final fill = selected
        ? _blue
        : floatingBase
        ? (style.dark ? const Color(0x99202020) : const Color(0x92ffffff))
        : _neutral;
    final side = BorderSide(
      color: clear
          ? Colors.transparent
          : selected
          ? _edge.withValues(alpha: insideTrack ? .22 : .54)
          : _edge,
      width: borderWidth,
    );
    return ShapeDecoration(
      color: highContrast
          ? (selected ? AtryumStyle.blue : style.surface)
          : clear
          ? null
          : fill,
      shape: highContrast
          ? StadiumBorder(side: side)
          : _GlassStadiumBorder(dark: style.dark, side: side),
    );
  }

  Widget backdrop(Widget child, {double sigma = 5}) {
    if (highContrast || MediaQuery.disableAnimationsOf(context)) return child;
    return ClipRRect(
      borderRadius: AtryumStyle.capsule,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: child,
      ),
    );
  }

  Widget segments(Widget child) {
    if (highContrast) return child;
    final theme = Theme.of(context);
    final segmentedStyle =
        theme.segmentedButtonTheme.style ?? const ButtonStyle();
    final textStyle = theme.textButtonTheme.style ?? const ButtonStyle();
    return Theme(
      data: theme.copyWith(
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: segmentedStyle.copyWith(
            backgroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.disabled)) {
                return segmentedStyle.backgroundColor?.resolve(states);
              }
              return states.contains(WidgetState.selected) ? _blue : _neutral;
            }),
            side: WidgetStatePropertyAll(BorderSide(color: _edge)),
            shape: WidgetStatePropertyAll(
              _GlassStadiumBorder(dark: style.dark),
            ),
          ),
        ),
        toggleButtonsTheme: theme.toggleButtonsTheme.copyWith(
          fillColor: _blue,
          borderColor: _edge,
          selectedBorderColor: _edge,
        ),
        // ToggleButtons inherits this layer for its internal TextButtons.
        textButtonTheme: TextButtonThemeData(
          style: textStyle.copyWith(
            backgroundBuilder: (context, states, child) {
              if (states.contains(WidgetState.disabled)) return child!;
              return Ink(
                decoration: BoxDecoration(
                  gradient: _glassGradient(Colors.transparent, style.dark),
                ),
                child: child,
              );
            },
          ),
        ),
      ),
      child: child,
    );
  }

  Widget filters(Widget child) {
    if (highContrast) return child;
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        // RawChip adds an underlying Material even when its ink is translucent.
        canvasColor: Colors.transparent,
        chipTheme: theme.chipTheme.copyWith(
          shape: _GlassStadiumBorder(dark: style.dark),
          side: BorderSide(color: _edge),
          backgroundColor: _neutral,
          selectedColor: _blue,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: primaryAction(
            theme.filledButtonTheme.style ?? const ButtonStyle(),
          ),
        ),
      ),
      child: child,
    );
  }

  ButtonStyle primaryAction(ButtonStyle base) {
    if (highContrast) return base;
    return base.copyWith(
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? base.backgroundColor?.resolve(states)
            : Colors.transparent,
      ),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? base.foregroundColor?.resolve(states)
            : AtryumStyle.white,
      ),
      backgroundBuilder: (context, states, child) {
        if (states.contains(WidgetState.disabled)) return child!;
        return Ink(decoration: surface(selected: true), child: child);
      },
    );
  }
}

// The tint stays translucent through the center. A broad reflection near the
// bottom is separate from the thin highlight that follows the edge.
LinearGradient _glassGradient(Color fill, bool dark) => LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [
    Color.alphaBlend(Colors.black.withValues(alpha: dark ? .20 : .11), fill),
    Color.alphaBlend(Colors.black.withValues(alpha: .06), fill),
    fill,
    Color.alphaBlend(Colors.white.withValues(alpha: dark ? .08 : .12), fill),
    Color.alphaBlend(Colors.white.withValues(alpha: dark ? .24 : .36), fill),
  ],
  stops: const [0, .24, .58, .82, 1],
);

/// Adds a soft rim without changing the native stadium geometry.
class _GlassStadiumBorder extends StadiumBorder {
  const _GlassStadiumBorder({required this.dark, super.side});

  final bool dark;

  @override
  StadiumBorder copyWith({BorderSide? side}) =>
      _GlassStadiumBorder(dark: dark, side: side ?? this.side);

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is _GlassStadiumBorder
      ? copyWith(side: BorderSide.lerp(a.side, side, t))
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is _GlassStadiumBorder
      ? b.copyWith(side: BorderSide.lerp(side, b.side, t))
      : super.lerpTo(b, t);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.color.a == 0 || rect.isEmpty) {
      return;
    }
    final rimStrength = side.color.a;
    final rim = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.white.withValues(alpha: rimStrength * (dark ? 1.18 : 1.55)),
        side.color,
        side.color,
        Colors.white.withValues(alpha: rimStrength * (dark ? 2.45 : 2.75)),
      ],
      stops: const [0, .24, .68, 1],
    );
    final boundary = RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.shortestSide / 2),
    );
    final inside = boundary.deflate(side.strokeInset);
    canvas
      ..drawDRRect(
        boundary.inflate(side.strokeOutset),
        inside,
        Paint()..shader = rim.createShader(rect),
      )
      ..save()
      ..clipRRect(inside)
      ..drawRRect(
        inside,
        Paint()
          ..shader = rim.createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      )
      ..restore();
  }

  // RawChip supplies its animated fill here, including its selected state.
  @override
  void paintInterior(
    Canvas canvas,
    Rect rect,
    Paint paint, {
    TextDirection? textDirection,
  }) {
    super.paintInterior(
      canvas,
      rect,
      paint.color.a == 0 || paint.shader != null || paint.maskFilter != null
            ? paint
            : Paint()
        ..shader = _glassGradient(paint.color, dark).createShader(rect),
      textDirection: textDirection,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _GlassStadiumBorder && other.dark == dark && other.side == side;

  @override
  int get hashCode => Object.hash(dark, side);
}
