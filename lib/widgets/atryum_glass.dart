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
      style.dark ? const Color(0x563e3e3e) : const Color(0x66ffffff);

  Color get _blue => AtryumStyle.blue.withValues(alpha: style.dark ? .86 : .92);

  Color get _edge => highContrast
      ? style.stroke
      : style.dark
      ? const Color(0x55ffffff)
      : const Color(0x49343434);

  BoxDecoration surface({
    bool selected = false,
    double borderWidth = 1,
    bool floating = false,
    bool floatingBase = false,
  }) {
    final fill = selected
        ? _blue
        : floatingBase
        ? (style.dark ? const Color(0xa1242424) : const Color(0xa5ffffff))
        : _neutral;
    return BoxDecoration(
      borderRadius: AtryumStyle.capsule,
      color: highContrast
          ? (selected ? AtryumStyle.blue : style.surface)
          : null,
      gradient: highContrast ? null : _glassGradient(fill, style.dark),
      border: Border.all(
        color: selected ? AtryumStyle.rim.withValues(alpha: .72) : _edge,
        width: borderWidth,
      ),
      boxShadow: floating && selected && !highContrast
          ? [
              BoxShadow(
                color: AtryumStyle.black.withValues(
                  alpha: style.dark ? .24 : .13,
                ),
                blurRadius: 7,
                offset: const Offset(0, 2),
              ),
            ]
          : null,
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
          selectedBorderColor: AtryumStyle.rim.withValues(alpha: .68),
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

// Keep the glints at the rim and the soft inner shade near the base so the
// center has an even tint behind the label.
LinearGradient _glassGradient(Color fill, bool dark) => LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [
    Color.alphaBlend(Colors.white.withValues(alpha: dark ? .19 : .25), fill),
    Color.alphaBlend(Colors.white.withValues(alpha: .06), fill),
    fill,
    Color.alphaBlend(Colors.black.withValues(alpha: dark ? .17 : .11), fill),
    Color.alphaBlend(Colors.white.withValues(alpha: dark ? .12 : .20), fill),
  ],
  stops: const [0, .14, .53, .88, 1],
);

/// Adds a soft rim without changing the native stadium geometry.
class _GlassStadiumBorder extends StadiumBorder {
  const _GlassStadiumBorder({required this.dark, super.side});

  final bool dark;

  @override
  StadiumBorder copyWith({BorderSide? side}) =>
      _GlassStadiumBorder(dark: dark, side: side ?? this.side);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    super.paint(canvas, rect, textDirection: textDirection);
    final inside = getInnerPath(rect, textDirection: textDirection);
    canvas
      ..save()
      ..clipPath(inside)
      ..drawPath(
        inside,
        Paint()
          ..shader = _glassGradient(Colors.transparent, dark).createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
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
      Paint()..shader = _glassGradient(paint.color, dark).createShader(rect),
      textDirection: textDirection,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _GlassStadiumBorder && other.dark == dark && other.side == side;

  @override
  int get hashCode => Object.hash(dark, side);
}
