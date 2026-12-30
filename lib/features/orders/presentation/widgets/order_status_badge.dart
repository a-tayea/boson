import 'package:boson/core/theme/boson_colors.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/widgets/boson_dot.dart';
import 'package:boson/features/orders/presentation/order_display.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

const _stages = 4;

/// Status with a small track of the four stages.
///
/// Color never stands alone; the label is always shown.
class OrderStatusBadge extends StatelessWidget {
  /// Creates a badge for [status].
  const OrderStatusBadge({required this.status, super.key});

  /// `pending`, `confirmed`, `shipped`, `delivered`, or `cancelled`.
  final String status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cancelled = status == 'cancelled';
    final progress = orderProgressIndex(status);
    final label = switch (status) {
      'pending' => l10n.orderStatusPending,
      'confirmed' => l10n.orderStatusConfirmed,
      'shipped' => l10n.orderStatusShipped,
      'delivered' => l10n.orderStatusDelivered,
      'cancelled' => l10n.orderStatusCancelled,
      _ => status,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (cancelled) ...[
          const BosonDot(
            size: 9,
            color: BosonColors.error,
            fill: BosonDotFill.none,
          ),
          const SizedBox(width: 7),
        ] else if (progress != null) ...[
          for (var index = 0; index < _stages; index++) ...[
            if (index > 0) const SizedBox(width: 3),
            _stop(index.compareTo(progress)),
          ],
          const SizedBox(width: 9),
        ],
        Text(
          label,
          style: BosonTypeScale.of(context).labelMd.copyWith(
            color: cancelled ? BosonColors.error : BosonColors.onSurface,
          ),
        ),
      ],
    );
  }

  Widget _stop(int offset) {
    if (offset == 0) {
      return const BosonDot(size: 10);
    }
    return BosonDot(
      size: 5,
      color: offset < 0 ? BosonColors.primary : BosonColors.outline,
    );
  }
}
