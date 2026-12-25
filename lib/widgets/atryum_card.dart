import 'package:flutter/material.dart';

import '../constants/atryum_style.dart';

Gradient atryumPhotoShade({bool finished = false}) {
  return LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      const Color(0x15ffffff),
      Colors.transparent,
      finished ? const Color(0xb8000000) : const Color(0x94000000),
      const Color(0xd2000000),
      const Color(0xe8000000),
    ],
    stops: finished ? [0, .13, .39, .65, 1] : [0, .18, .45, .73, 1],
  );
}

class AtryumCard extends StatelessWidget {
  const AtryumCard({
    super.key,
    this.margin,
    this.clipBehavior,
    this.color,
    this.photo = false,
    required this.child,
  });

  final EdgeInsetsGeometry? margin;
  final Clip? clipBehavior;
  final Color? color;
  final bool photo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = CardTheme.of(context);
    final shape = theme.shape;
    final outline = shape is OutlinedBorder
        ? shape.copyWith(side: BorderSide.none)
        : const RoundedRectangleBorder(borderRadius: AtryumStyle.poster);
    return Padding(
      padding: margin ?? theme.margin ?? const EdgeInsets.all(4),
      child: AtryumCardSurface(
        outline: outline,
        photo: photo,
        color: color,
        child: Card(
          margin: EdgeInsets.zero,
          shape: outline,
          color: Colors.transparent,
          elevation: 0,
          clipBehavior: clipBehavior,
          child: child,
        ),
      ),
    );
  }
}

/// Paints elevation outside the content bounds.
class AtryumCardSurface extends StatelessWidget {
  const AtryumCardSurface({
    super.key,
    required this.outline,
    this.photo = false,
    this.color,
    required this.child,
  });

  final ShapeBorder outline;
  final bool photo;
  final Color? color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final face =
        color ?? (dark ? const Color(0xff252525) : const Color(0xfffbfaf9));
    final gradient = color == null
        ? LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? const [
                    Color(0xff383838),
                    Color(0xff282828),
                    Color(0xff202020),
                  ]
                : const [Colors.white, Color(0xfffaf9f8), Color(0xffeeecea)],
            stops: const [0, .42, 1],
          )
        : null;
    final faceDecoration = ShapeDecoration(
      shape: outline,
      color: gradient == null ? face : null,
      gradient: gradient,
    );
    final shadowColor = Colors.black.withValues(alpha: dark ? .51 : .17);
    final shadow = ShapeDecoration(
      shape: outline,
      shadows: [
        BoxShadow(
          color: shadowColor,
          blurRadius: 28,
          offset: const Offset(0, 9),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: dark ? .22 : .07),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    );
    if (photo) return DecoratedBox(decoration: shadow, child: child);

    final surface = DecoratedBox(decoration: faceDecoration);
    return DecoratedBox(
      decoration: shadow,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(child: IgnorePointer(child: surface)),
          child,
        ],
      ),
    );
  }
}
