import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A formatted price with the pounds large and the rest small.
///
/// The text stays one string, so it is read, found, and copied as a whole.
class PriceText extends StatelessWidget {
  /// Creates a price from [text], such as `48,990.00 EGP`.
  const PriceText(
    this.text, {
    required this.style,
    this.minorColor,
    this.textAlign,
    super.key,
  });

  /// The formatted amount.
  final String text;

  /// Style of the pounds.
  final TextStyle style;

  /// Color of the piasters and currency. Defaults to the quiet text color.
  final Color? minorColor;

  /// Alignment when the price wraps.
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final split = text.lastIndexOf('.');
    if (split <= 0) {
      return Text(text, style: style, textAlign: textAlign);
    }
    final size = style.fontSize ?? 17;
    return Text.rich(
      TextSpan(
        text: text.substring(0, split),
        children: [
          TextSpan(
            text: text.substring(split),
            style: TextStyle(
              fontSize: math.max<double>(11, (size * 0.62).roundToDouble()),
              fontWeight: FontWeight.w400,
              letterSpacing: 0,
              color:
                  minorColor ?? Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      style: style,
      textAlign: textAlign,
    );
  }
}
