import 'dart:math' as math;

import 'package:flutter/material.dart';

enum AtryumBackdropVariant { general, profile }

/// Paints the backdrop behind the entire route, outside scrollable content.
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
    return _LayeredBackdrop(variant: variant, dark: dark);
  }

  static Rect _profileBounds(Size viewport) {
    final width = math.min(viewport.width * 1.04, viewport.height * .58);
    final height = width / _artRatio;
    return Rect.fromLTWH(
      viewport.width - width * .90,
      viewport.height * .35 - height * .48,
      width,
      height,
    );
  }
}

class _LayeredBackdrop extends StatelessWidget {
  const _LayeredBackdrop({required this.variant, required this.dark});

  final AtryumBackdropVariant variant;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final density = MediaQuery.devicePixelRatioOf(context);
    const grain = .25;
    final ambient = dark ? const Color(0x1e454953) : const Color(0xbaffffff);

    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final viewport = constraints.biggest;
          final bounds = _symbolBounds(viewport);
          final profile = variant == AtryumBackdropVariant.profile;
          final ratio = AtryumBackdrop._artRatio;
          final decodedWidth =
              (math.max(bounds.width, bounds.height * ratio) * density / 64)
                  .ceil() *
              64;

          Widget symbol = Image.asset(
            // The mask was denoised at the source, then rendered at 1712 × 3672.
            'assets/atryum/backdrop-symbol-mask.png',
            cacheWidth: decodedWidth.clamp(64, 1712),
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
            color: dark ? const Color(0xff2a2c2f) : const Color(0xffdfe0e0),
            excludeFromSemantics: true,
          );
          if (profile || bounds.width < viewport.width) {
            symbol = _fade(
              symbol,
              const LinearGradient(
                colors: [
                  Colors.transparent,
                  Colors.white,
                  Colors.white,
                  Colors.transparent,
                ],
                stops: [0, .14, .86, 1],
              ),
            );
          }
          if (profile) {
            symbol = _fade(
              symbol,
              const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.white,
                  Colors.white,
                  Colors.transparent,
                ],
                stops: [0, .28, .51, .67],
              ),
            );
          }

          return Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: dark
                        ? const [
                            Color(0xff0c0d0e),
                            Color(0xff111214),
                            Color(0xff0a0a0b),
                          ]
                        : const [
                            Color(0xfff8f7f5),
                            Color(0xfff1f0ee),
                            Color(0xfff5f4f3),
                          ],
                    stops: const [0, .56, 1],
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-.58, -.64),
                    radius: 1.14,
                    colors: [ambient, ambient.withValues(alpha: 0)],
                    stops: const [0, 1],
                  ),
                ),
              ),
              Positioned.fromRect(rect: bounds, child: symbol),
              DecoratedBox(
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: const AssetImage(
                      'assets/atryum/backdrop-micrograin.png',
                    ),
                    fit: BoxFit.none,
                    repeat: ImageRepeat.repeat,
                    alignment: Alignment.topLeft,
                    // Each tile texel maps to one physical screen pixel.
                    scale: density,
                    opacity: grain,
                    filterQuality: FilterQuality.none,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Rect _symbolBounds(Size viewport) {
    if (variant == AtryumBackdropVariant.profile) {
      return AtryumBackdrop._profileBounds(viewport);
    }
    final width = math.min(viewport.width, viewport.height * .63);
    return Rect.fromLTWH(
      (viewport.width - width) / 2,
      0,
      width,
      viewport.height,
    );
  }

  Widget _fade(Widget child, Gradient gradient) => ShaderMask(
    shaderCallback: gradient.createShader,
    blendMode: BlendMode.dstIn,
    child: child,
  );
}
