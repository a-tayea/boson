import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:flutter/material.dart';

/// Centered catalog message, with one action when the screen can recover.
class CatalogFeedback extends StatelessWidget {
  /// Creates a message. [actionLabel] and [onAction] are shown together.
  const CatalogFeedback({
    required this.title,
    this.icon = Icons.devices_other_outlined,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  /// Heading.
  final String title;

  /// Tonal icon above [title].
  final IconData icon;

  /// Button label. Omitted when there is no action.
  final String? actionLabel;

  /// Button action.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final label = actionLabel;
    final action = onAction;
    return Padding(
      padding: const EdgeInsetsDirectional.all(BosonSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              shape: BoxShape.circle,
            ),
            child: SizedBox.square(
              dimension: 56,
              child: Icon(icon, size: 28, color: scheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: BosonSpacing.lg),
          Text(
            title,
            textAlign: TextAlign.center,
            style: type.headlineSm.copyWith(color: scheme.onSurface),
          ),
          if (label != null && action != null) ...[
            const SizedBox(height: BosonSpacing.lg),
            FilledButton(onPressed: action, child: Text(label)),
          ],
        ],
      ),
    );
  }
}
