import 'package:boson/core/theme/boson_colors.dart';
import 'package:flutter/material.dart';

/// White slider handle with an ink ring and the particle inside.
class BosonRangeThumb extends RangeSliderThumbShape {
  /// Creates the handle.
  const BosonRangeThumb();

  static const _radius = 12.0;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) {
    return const Size.fromRadius(_radius);
  }

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required SliderThemeData sliderTheme,
    bool isDiscrete = false,
    bool isEnabled = false,
    bool? isOnTop,
    TextDirection? textDirection,
    Thumb? thumb,
    bool? isPressed,
  }) {
    context.canvas
      ..drawCircle(center, _radius, Paint()..color = BosonColors.surface)
      ..drawCircle(
        center,
        _radius - 0.75,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = BosonColors.primary,
      )
      ..drawCircle(center, 5, Paint()..color = BosonColors.secondary);
  }
}
