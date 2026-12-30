import 'package:flutter/material.dart';

/// Line drawings for places where a 24 dp icon would look heavy.
enum BosonGlyphs {
  /// Empty cart.
  cart,

  /// Nothing found.
  search,

  /// Something failed.
  alert,

  /// Done.
  check,

  /// A message was sent.
  mail,

  /// Orders.
  receipt,

  /// Wishlist.
  heart,

  /// Phones category.
  phone,

  /// Tablets category.
  tablet,

  /// Appliances category.
  appliance,

  /// Any other category.
  parcel,
}

/// Draws one of [BosonGlyphs] at [size]. Decorative, so it has no semantics.
class BosonGlyph extends StatelessWidget {
  /// Creates a drawing.
  const BosonGlyph(
    this.glyph, {
    this.size = 34,
    this.strokeWidth = 1.8,
    this.color,
    super.key,
  });

  /// What to draw.
  final BosonGlyphs glyph;

  /// Width and height.
  final double size;

  /// Line width in logical pixels.
  final double strokeWidth;

  /// Line color. Defaults to the surface text color.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GlyphPainter(
        glyph: glyph,
        strokeWidth: strokeWidth,
        color: color ?? Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter({
    required this.glyph,
    required this.strokeWidth,
    required this.color,
  });

  final BosonGlyphs glyph;
  final double strokeWidth;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final (path, box) = _pathFor(glyph);
    final scale = size.shortestSide / box;
    canvas
      ..save()
      ..scale(scale)
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = strokeWidth / scale
          ..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) {
    return oldDelegate.glyph != glyph ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.color != color;
  }
}

/// The path and the side of the square it is drawn in.
(Path, double) _pathFor(BosonGlyphs glyph) {
  final path = Path();
  switch (glyph) {
    case BosonGlyphs.cart:
      path
        ..moveTo(3, 4.5)
        ..relativeLineTo(2.4, 0)
        ..relativeLineTo(2.2, 10.6)
        ..relativeLineTo(10.2, 0)
        ..relativeLineTo(2, -7.6)
        ..lineTo(6.1, 7.5)
        ..addOval(Rect.fromCircle(center: const Offset(9, 19), radius: 1.4))
        ..addOval(Rect.fromCircle(center: const Offset(16.5, 19), radius: 1.4));
      return (path, 24);
    case BosonGlyphs.search:
      path
        ..addOval(Rect.fromCircle(center: const Offset(11, 11), radius: 6.5))
        ..moveTo(16, 16)
        ..lineTo(20.5, 20.5);
      return (path, 24);
    case BosonGlyphs.alert:
      path
        ..moveTo(12, 5.5)
        ..lineTo(12, 13.5)
        ..moveTo(12, 17.7)
        ..lineTo(12, 17.8);
      return (path, 24);
    case BosonGlyphs.check:
      path
        ..moveTo(5, 12.5)
        ..lineTo(9.7, 17.2)
        ..lineTo(19.5, 7);
      return (path, 24);
    case BosonGlyphs.mail:
      path
        ..addRRect(_box(3, 5.5, 18, 13, 2))
        ..moveTo(3.5, 7)
        ..lineTo(12, 13.5)
        ..lineTo(20.5, 7);
      return (path, 24);
    case BosonGlyphs.receipt:
      path
        ..moveTo(6, 3.5)
        ..lineTo(18, 3.5)
        ..lineTo(18, 20.5)
        ..lineTo(15.6, 18.9)
        ..lineTo(13.2, 20.5)
        ..lineTo(12, 19.7)
        ..lineTo(10.8, 20.5)
        ..lineTo(8.4, 18.9)
        ..lineTo(6, 20.5)
        ..close()
        ..moveTo(9, 8.5)
        ..lineTo(15, 8.5)
        ..moveTo(9, 12.5)
        ..lineTo(15, 12.5);
      return (path, 24);
    case BosonGlyphs.heart:
      path
        ..moveTo(12, 20)
        ..cubicTo(12, 20, 4, 15.2, 4, 9.3)
        ..cubicTo(4, 6.8, 5.9, 5, 8.1, 5)
        ..cubicTo(9.8, 5, 11.2, 5.9, 12, 7.4)
        ..cubicTo(12.8, 5.9, 14.2, 5, 15.9, 5)
        ..cubicTo(18.1, 5, 20, 6.8, 20, 9.3)
        ..cubicTo(20, 15.2, 12, 20, 12, 20)
        ..close();
      return (path, 24);
    case BosonGlyphs.phone:
      path
        ..addRRect(_box(17, 6, 26, 48, 5))
        ..moveTo(27, 11)
        ..lineTo(33, 11);
      return (path, 60);
    case BosonGlyphs.tablet:
      path
        ..addRRect(_box(7, 14, 46, 34, 4))
        ..moveTo(12, 23)
        ..lineTo(12, 39);
      return (path, 60);
    case BosonGlyphs.appliance:
      path
        ..addRRect(_box(15, 6, 30, 48, 4))
        ..moveTo(15, 24)
        ..lineTo(45, 24)
        ..moveTo(21, 13)
        ..lineTo(21, 19)
        ..moveTo(21, 30)
        ..lineTo(21, 39);
      return (path, 60);
    case BosonGlyphs.parcel:
      path
        ..addRRect(_box(10, 12, 40, 38, 4))
        ..moveTo(10, 24)
        ..lineTo(50, 24)
        ..moveTo(26, 33)
        ..lineTo(34, 33);
      return (path, 60);
  }
}

RRect _box(double left, double top, double width, double height, double r) {
  return RRect.fromRectAndRadius(
    Rect.fromLTWH(left, top, width, height),
    Radius.circular(r),
  );
}
