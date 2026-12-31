import 'package:boson/core/theme/boson_colors.dart';
import 'package:flutter/material.dart';

/// How much of a [BosonDot] is filled.
enum BosonDotFill {
  /// A solid particle.
  full,

  /// Half solid, half ring.
  half,

  /// Only the ring.
  none,
}

/// The small particle used for stock, status, and the selected option.
///
/// Decorative. A label always stands next to it.
class BosonDot extends StatelessWidget {
  /// Creates a dot.
  const BosonDot({
    this.size = 7,
    this.color = BosonColors.secondary,
    this.fill = BosonDotFill.full,
    super.key,
  });

  /// Outer diameter.
  final double size;

  /// Fill and ring color.
  final Color color;

  /// How much is filled.
  final BosonDotFill fill;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _DotPainter(color: color, fill: fill),
    );
  }
}

class _DotPainter extends CustomPainter {
  const _DotPainter({required this.color, required this.fill});

  final Color color;
  final BosonDotFill fill;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final solid = Paint()..color = color;
    if (fill == BosonDotFill.full) {
      canvas.drawCircle(center, radius, solid);
      return;
    }
    canvas.drawCircle(
      center,
      radius - 0.75,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = color,
    );
    if (fill == BosonDotFill.half) {
      canvas
        ..save()
        ..clipRect(Rect.fromLTWH(0, 0, size.width / 2, size.height))
        ..drawCircle(center, radius, solid)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_DotPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.fill != fill;
  }
}
