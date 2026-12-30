import 'package:boson/core/theme/boson_colors.dart';
import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/widgets/boson_dot.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// The four stages of an order on one line. The particle marks the current
/// one.
class OrderProgressTrack extends StatelessWidget {
  /// Creates a track at stage [current], counted from zero.
  const OrderProgressTrack({required this.current, super.key});

  /// Index of the current stage.
  final int current;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final labels = [
      l10n.orderStatusPending,
      l10n.orderStatusConfirmed,
      l10n.orderStatusShipped,
      l10n.orderStatusDelivered,
    ];
    return Semantics(
      label: l10n.orderProgress,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (index, label) in labels.indexed)
            Expanded(
              child: Column(
                children: [
                  SizedBox(
                    height: 22,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Row(
                          children: [
                            _Line(
                              hidden: index == 0,
                              reached: index <= current,
                            ),
                            _Line(
                              hidden: index == labels.length - 1,
                              reached: index < current,
                            ),
                          ],
                        ),
                        _Stop(offset: index.compareTo(current)),
                      ],
                    ),
                  ),
                  const SizedBox(height: BosonSpacing.sm),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: type.caption.copyWith(
                      fontWeight: index == current
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: index <= current
                          ? scheme.onSurface
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.hidden, required this.reached});

  final bool hidden;
  final bool reached;

  @override
  Widget build(BuildContext context) {
    final color = reached ? BosonColors.primary : BosonColors.outline;
    return Expanded(
      child: SizedBox(
        height: 1.5,
        child: hidden ? null : ColoredBox(color: color),
      ),
    );
  }
}

class _Stop extends StatelessWidget {
  const _Stop({required this.offset});

  /// Negative for a past stage, zero for the current one.
  final int offset;

  @override
  Widget build(BuildContext context) {
    if (offset < 0) {
      return const BosonDot(size: 9, color: BosonColors.primary);
    }
    final current = offset == 0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: BosonColors.surface,
        shape: BoxShape.circle,
        border: Border.all(
          color: current ? BosonColors.primary : BosonColors.disabledIcon,
          width: 1.5,
        ),
      ),
      child: SizedBox.square(
        dimension: current ? 22 : 9,
        child: current ? const Center(child: BosonDot(size: 11)) : null,
      ),
    );
  }
}
