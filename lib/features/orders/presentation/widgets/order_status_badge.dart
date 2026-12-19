import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_status_colors.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Status chip. Color never stands alone; the label is always shown.
class OrderStatusBadge extends StatelessWidget {
  /// Creates a badge for [status].
  const OrderStatusBadge({required this.status, super.key});

  /// `pending`, `confirmed`, `shipped`, `delivered`, or `cancelled`.
  final String status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final statusColors = BosonStatusColors.of(context);
    final type = BosonTypeScale.of(context);
    final (background, foreground, label) = switch (status) {
      'pending' => (
        statusColors.warningContainer,
        statusColors.onWarningContainer,
        l10n.orderStatusPending,
      ),
      'confirmed' => (
        statusColors.infoContainer,
        statusColors.onInfoContainer,
        l10n.orderStatusConfirmed,
      ),
      'shipped' => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
        l10n.orderStatusShipped,
      ),
      'delivered' => (
        statusColors.successContainer,
        statusColors.onSuccessContainer,
        l10n.orderStatusDelivered,
      ),
      'cancelled' => (
        scheme.errorContainer,
        scheme.onErrorContainer,
        l10n.orderStatusCancelled,
      ),
      _ => (scheme.surfaceContainer, scheme.onSurfaceVariant, status),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: const BorderRadius.all(Radius.circular(999)),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: BosonSpacing.sm,
          vertical: BosonSpacing.xs,
        ),
        child: Text(label, style: type.labelSm.copyWith(color: foreground)),
      ),
    );
  }
}
