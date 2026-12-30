import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/widgets/boson_dot.dart';
import 'package:flutter/material.dart';

/// A particle and the words that explain it.
class BosonDotLabel extends StatelessWidget {
  /// Creates a label.
  const BosonDotLabel({
    required this.label,
    required this.dot,
    required this.color,
    this.large = false,
    super.key,
  });

  /// What the particle means.
  final String label;

  /// The particle in front.
  final BosonDot dot;

  /// Text color.
  final Color color;

  /// Uses the body size instead of the caption size.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        dot,
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: (large ? type.bodySm : type.caption).copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
