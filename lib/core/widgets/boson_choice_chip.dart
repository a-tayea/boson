import 'package:boson/core/theme/boson_colors.dart';
import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/widgets/boson_dot.dart';
import 'package:flutter/material.dart';

/// One option out of a few. The particle marks the selected one.
class BosonChoiceChip extends StatelessWidget {
  /// Creates an option. A null [onSelected] crosses it out.
  const BosonChoiceChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  /// Option name.
  final String label;

  /// Whether this is the current choice.
  final bool selected;

  /// Called with the new state.
  final ValueChanged<bool>? onSelected;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    final enabled = onSelected != null;
    final border = switch ((selected, enabled)) {
      (true, true) => const BorderSide(color: BosonColors.primary, width: 1.5),
      (true, false) => const BorderSide(
        color: BosonColors.disabledIcon,
        width: 1.5,
      ),
      _ => const BorderSide(color: BosonColors.outline),
    };
    final text = Text(
      label,
      style: type.bodySm.copyWith(
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
        color: enabled ? BosonColors.onSurface : BosonColors.disabled,
        decoration: enabled || selected ? null : TextDecoration.lineThrough,
        decorationColor: BosonColors.disabled,
      ),
    );
    return ChoiceChip(
      label: selected
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (enabled)
                  const BosonDot()
                else
                  const BosonDot(
                    size: 8,
                    color: BosonColors.disabledIcon,
                    fill: BosonDotFill.none,
                  ),
                const SizedBox(width: BosonSpacing.sm),
                Flexible(child: text),
              ],
            )
          : text,
      selected: selected,
      onSelected: onSelected,
      showCheckmark: false,
      side: border,
      shape: enabled || selected
          ? const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(BosonRadii.md)),
            )
          : const DashedBorder(radius: BosonRadii.md),
    );
  }
}

/// A rounded rectangle with a dashed outline.
class DashedBorder extends OutlinedBorder {
  /// Creates the border.
  const DashedBorder({required this.radius, super.side});

  /// Corner radius.
  final double radius;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    return Path()..addRRect(_rounded(rect).deflate(side.strokeInset));
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return Path()..addRRect(_rounded(rect));
  }

  RRect _rounded(Rect rect) {
    return RRect.fromRectAndRadius(rect, Radius.circular(radius));
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) {
      return;
    }
    final paint = side.toPaint();
    final outline = Path()..addRRect(_rounded(rect).deflate(side.width / 2));
    for (final metric in outline.computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += 7) {
        canvas.drawPath(metric.extractPath(start, start + 4), paint);
      }
    }
  }

  @override
  DashedBorder copyWith({BorderSide? side}) {
    return DashedBorder(radius: radius, side: side ?? this.side);
  }

  @override
  ShapeBorder scale(double t) {
    return DashedBorder(radius: radius * t, side: side.scale(t));
  }

  @override
  bool operator ==(Object other) {
    return other is DashedBorder &&
        other.radius == radius &&
        other.side == side;
  }

  @override
  int get hashCode => Object.hash(radius, side);
}
