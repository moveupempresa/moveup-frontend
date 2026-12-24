import 'dart:math' as math;

import 'package:flutter/material.dart';

enum AtryumBackdropVariant { general, profile }

/// Paints a single copy of the original artwork behind the entire route.
class AtryumBackdrop extends StatelessWidget {
  const AtryumBackdrop({
    super.key,
    this.variant = AtryumBackdropVariant.general,
  });

  final AtryumBackdropVariant variant;
  static const _artRatio = 856 / 1836;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Match the flat areas of the artwork where it blends into the viewport.
    final base = dark ? const Color(0xff0a0a0a) : const Color(0xfff6f5f3);
    final image = Image.asset(
      dark
          ? 'assets/atryum/backdrop-dark.png'
          : 'assets/atryum/backdrop-light.png',
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      color: dark ? null : base.withValues(alpha: .28),
      colorBlendMode: BlendMode.srcOver,
    );
    // Keep the darkest grains in the light artwork behind the existing blue
    // links at a readable luminance as content scrolls across the symbol.
    final artwork = dark
        ? image
        : ClipRect(
            child: ColorFiltered(
              colorFilter: const ColorFilter.mode(
                Color(0xffdddddc),
                BlendMode.lighten,
              ),
              child: image,
            ),
          );

    return RepaintBoundary(
      child: ColoredBox(
        color: base,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final viewport = constraints.biggest;
            if (variant == AtryumBackdropVariant.profile) {
              return _profile(viewport, artwork, base);
            }

            final maxWidth = viewport.height * .63;
            if (viewport.width <= maxWidth) return artwork;

            // On wide screens, feather the artwork into the surrounding
            // background so its center stays visible at a proportional scale.
            return Center(
              child: SizedBox(
                width: maxWidth,
                height: viewport.height,
                child: _fadeSides(artwork, base),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _profile(Size viewport, Widget artwork, Color base) {
    final width = math.min(viewport.width * 1.04, viewport.height * .58);
    final height = width / _artRatio;
    final clear = base.withValues(alpha: 0);
    return Stack(
      children: [
        Positioned(
          right: -width * .10,
          top: viewport.height * .35 - height * .48,
          width: width,
          height: height,
          child: _fadeSides(
            DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [base, clear, clear, base],
                  stops: const [0, .28, .51, .67],
                ),
              ),
              child: artwork,
            ),
            base,
          ),
        ),
      ],
    );
  }

  Widget _fadeSides(Widget artwork, Color base) {
    final clear = base.withValues(alpha: 0);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [base, clear, clear, base],
          stops: const [0, .14, .86, 1],
        ),
      ),
      child: artwork,
    );
  }
}
