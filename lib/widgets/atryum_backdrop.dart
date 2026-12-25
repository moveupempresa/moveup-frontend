import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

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
    final artwork = dark ? image : _emphasizeLightSymbol(image);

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

  Widget _emphasizeLightSymbol(Widget image) {
    // Keep the existing grain. The second layer shades only the broad tones
    // of the symbol by blurring a mask derived from the same artwork.
    const strength = 7.9;
    const paperTone = 244.6;
    final shade = ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 1.6, sigmaY: 1.6),
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          0, 0, 0, 0, 0, // Red
          0, 0, 0, 0, 0, // Green
          0, 0, 0, 0, 0, // Blue
          0, -strength, 0, 0, paperTone * strength,
        ]),
        child: image,
      ),
    );

    // Retain the existing contrast floor for blue text over the background.
    const contrastFloor = ColorFilter.mode(
      Color(0xffdddddc),
      BlendMode.lighten,
    );
    final shadedArtwork = ColorFiltered(
      colorFilter: contrastFloor,
      child: Stack(fit: StackFit.expand, children: [image, shade]),
    );
    // Let the original fine grain show through where the stronger shade hits
    // the contrast floor. Both layers share the same minimum luminance.
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          shadedArtwork,
          Opacity(
            opacity: .16,
            child: ColorFiltered(colorFilter: contrastFloor, child: image),
          ),
        ],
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
