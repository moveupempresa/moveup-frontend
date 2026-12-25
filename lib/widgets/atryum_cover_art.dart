import 'package:flutter/material.dart';

enum AtryumCoverDesign { sculpturalLiquid, sculptedRelief }

class AtryumCoverArt extends StatelessWidget {
  const AtryumCoverArt({
    super.key,
    required this.design,
    this.icon,
    this.iconSize = 28,
  });

  final AtryumCoverDesign design;
  final IconData? icon;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _CoverLight(dark, design)),
          if (design == AtryumCoverDesign.sculptedRelief)
            Align(
              alignment: const Alignment(.82, -.42),
              child: FractionallySizedBox(
                widthFactor: .68,
                heightFactor: .80,
                child: Image.asset(
                  'assets/atryum/cover-symbol-relief.png',
                  opacity: AlwaysStoppedAnimation(dark ? .78 : .84),
                  filterQuality: FilterQuality.medium,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          if (icon != null)
            Center(
              child: Icon(
                icon,
                size: iconSize,
                color: dark ? Colors.white : Colors.black,
              ),
            ),
        ],
      ),
    );
  }
}

class _CoverLight extends CustomPainter {
  const _CoverLight(this.dark, this.design);

  final bool dark;
  final AtryumCoverDesign design;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final colors = dark
        ? const [Color(0xff363c45), Color(0xff272c34), Color(0xff181b21)]
        : const [Color(0xfffafaf9), Color(0xffe6e8ec), Color(0xffcbd1d9)];
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
          stops: const [0, .45, 1],
        ).createShader(bounds),
    );

    canvas.save();
    canvas.clipRect(bounds);
    _paintSculpture(
      canvas,
      size,
      quiet: design == AtryumCoverDesign.sculptedRelief,
    );
    canvas.restore();
  }

  void _paintSculpture(Canvas canvas, Size size, {required bool quiet}) {
    final w = size.width;
    final h = size.height;
    final bounds = Offset.zero & size;
    final shadow = Path()
      ..moveTo(-.15 * w, .46 * h)
      ..cubicTo(.20 * w, -.04 * h, .40 * w, .74 * h, .65 * w, .49 * h)
      ..cubicTo(.84 * w, .27 * h, .87 * w, -.02 * h, 1.14 * w, .14 * h)
      ..lineTo(1.14 * w, .86 * h)
      ..cubicTo(.89 * w, .63 * h, .79 * w, .98 * h, .56 * w, .84 * h)
      ..cubicTo(.24 * w, .67 * h, .16 * w, .35 * h, -.15 * w, .73 * h)
      ..close();
    final crest = Path()
      ..moveTo(-.15 * w, .35 * h)
      ..cubicTo(.20 * w, -.21 * h, .43 * w, .53 * h, .66 * w, .31 * h)
      ..cubicTo(.89 * w, .08 * h, .96 * w, -.07 * h, 1.14 * w, .09 * h)
      ..lineTo(1.14 * w, .48 * h)
      ..cubicTo(.92 * w, .26 * h, .83 * w, .61 * h, .65 * w, .65 * h)
      ..cubicTo(.40 * w, .71 * h, .18 * w, .08 * h, -.15 * w, .52 * h)
      ..close();
    final lip = Path()
      ..moveTo(.06 * w, .30 * h)
      ..cubicTo(.29 * w, .11 * h, .45 * w, .68 * h, .66 * w, .56 * h)
      ..cubicTo(.83 * w, .46 * h, .89 * w, .20 * h, 1.13 * w, .35 * h)
      ..lineTo(1.13 * w, .51 * h)
      ..cubicTo(.93 * w, .34 * h, .84 * w, .62 * h, .66 * w, .72 * h)
      ..cubicTo(.44 * w, .84 * h, .28 * w, .25 * h, .06 * w, .36 * h)
      ..close();

    void shade(Path path, List<Color> colors, double softness) {
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: quiet
                ? colors
                      .map((color) => color.withValues(alpha: color.a * .52))
                      .toList()
                : colors,
          ).createShader(bounds)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            size.shortestSide * softness,
          ),
      );
    }

    shade(
      shadow,
      dark
          ? const [Color(0x32101317), Color(0xaf090d15), Color(0xd00b0f18)]
          : const [Color(0x30718197), Color(0xaa7b8b9e), Color(0xb6758293)],
      .085,
    );
    shade(
      crest,
      dark
          ? const [Color(0x36505b6b), Color(0x7d8593a6), Color(0xa18695ad)]
          : const [Color(0x82ffffff), Color(0xe6fffefb), Color(0xfaffffff)],
      .061,
    );
    shade(
      lip,
      dark
          ? const [Color(0x00466f9b), Color(0x5a89a7cb), Color(0x917d96b7)]
          : const [Color(0x006f93b8), Color(0x41678eb8), Color(0x7890b2d8)],
      quiet ? .096 : .046,
    );
    _glow(
      canvas,
      size,
      const Offset(.18, .99),
      const Size(.71, .66),
      dark ? const Color(0x94161a21) : const Color(0xc0e7e9ed),
    );
  }

  void _glow(
    Canvas canvas,
    Size size,
    Offset center,
    Size radii,
    Color color, {
    double angle = 0,
  }) {
    canvas.save();
    canvas.translate(size.width * center.dx, size.height * center.dy);
    canvas.rotate(angle);
    canvas.scale(size.width * radii.width, size.height * radii.height);
    const circle = Rect.fromLTWH(-1, -1, 2, 2);
    canvas.drawCircle(
      Offset.zero,
      1,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color,
            color.withValues(alpha: color.a * .44),
            color.withValues(alpha: 0),
          ],
          stops: const [0, .48, 1],
        ).createShader(circle),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CoverLight oldDelegate) =>
      oldDelegate.dark != dark || oldDelegate.design != design;
}
