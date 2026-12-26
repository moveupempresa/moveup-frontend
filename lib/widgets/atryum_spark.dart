import 'package:flutter/material.dart';

// Outline sampled from the interior of the original ATRYUM symbol.
class AtryumSpark extends StatelessWidget {
  const AtryumSpark({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size(18, 18),
      painter: _SparkPainter(Theme.of(context).colorScheme.onSurface),
    ),
  );
}

class _SparkPainter extends CustomPainter {
  const _SparkPainter(this.color);
  final Color color;
  static final _outline = Path()
    ..moveTo(43, 52)
    ..lineTo(39, 56)
    ..lineTo(39, 63)
    ..lineTo(40, 63)
    ..lineTo(40, 66)
    ..lineTo(41, 66)
    ..lineTo(43, 77)
    ..lineTo(45, 79)
    ..lineTo(45, 83)
    ..lineTo(43, 83)
    ..lineTo(27, 67)
    ..lineTo(27, 65)
    ..lineTo(24, 64)
    ..lineTo(14, 53)
    ..lineTo(7, 50)
    ..lineTo(6, 48)
    ..lineTo(4, 48)
    ..lineTo(0, 44)
    ..lineTo(1, 38)
    ..lineTo(3, 38)
    ..lineTo(5, 36)
    ..lineTo(8, 36)
    ..lineTo(8, 35)
    ..lineTo(19, 33)
    ..lineTo(19, 32)
    ..lineTo(27, 29)
    ..lineTo(30, 25)
    ..lineTo(32, 25)
    ..lineTo(32, 23)
    ..lineTo(34, 21)
    ..lineTo(36, 19)
    ..lineTo(38, 19)
    ..lineTo(43, 13)
    ..lineTo(45, 13)
    ..lineTo(50, 7)
    ..lineTo(52, 7)
    ..lineTo(58, 0)
    ..lineTo(61, 0)
    ..lineTo(61, 2)
    ..lineTo(59, 3)
    ..lineTo(59, 6)
    ..lineTo(57, 7)
    ..lineTo(57, 10)
    ..lineTo(55, 11)
    ..lineTo(55, 14)
    ..lineTo(53, 16)
    ..lineTo(53, 20)
    ..lineTo(52, 20)
    ..lineTo(52, 23)
    ..lineTo(51, 23)
    ..lineTo(51, 31)
    ..lineTo(53, 32)
    ..lineTo(53, 34)
    ..lineTo(56, 37)
    ..lineTo(58, 37)
    ..lineTo(58, 38)
    ..lineTo(60, 38)
    ..lineTo(60, 39)
    ..lineTo(62, 39)
    ..lineTo(66, 42)
    ..lineTo(69, 42)
    ..lineTo(69, 43)
    ..lineTo(75, 44)
    ..lineTo(77, 46)
    ..lineTo(83, 47)
    ..lineTo(83, 49)
    ..lineTo(49, 49)
    ..lineTo(49, 50)
    ..lineTo(46, 50)
    ..lineTo(46, 51)
    ..close();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 83, size.height / 83);
    canvas.drawPath(_outline, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SparkPainter oldDelegate) => oldDelegate.color != color;
}
