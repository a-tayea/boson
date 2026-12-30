import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/widgets/boson_dot.dart';
import 'package:flutter/material.dart';

/// A tappable option in a filter or a category bar.
///
/// The selected one has an ink outline and the particle.
class BosonOptionPill extends StatelessWidget {
  /// Creates an option. A null [onPressed] ignores taps.
  const BosonOptionPill({
    required this.label,
    required this.selected,
    required this.onPressed,
    super.key,
  });

  /// Option name.
  final String label;

  /// Whether this option applies.
  final bool selected;

  /// Picks the option.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(BosonRadii.md),
      side: selected
          ? BorderSide(color: scheme.primary, width: 1.5)
          : BorderSide(color: scheme.outline),
    );
    return Material(
      color: scheme.surface,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: BosonSpacing.touchTarget,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: BosonSpacing.lg,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  const BosonDot(),
                  const SizedBox(width: BosonSpacing.sm),
                ],
                Flexible(
                  child: Text(
                    label,
                    style: type.bodySm.copyWith(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
