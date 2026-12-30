import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Compact rating, or "No ratings yet" when nothing has been rated.
class RatingLabel extends StatelessWidget {
  /// Creates a label for [rating].
  const RatingLabel({required this.rating, super.key});

  /// Seeded rating summary.
  final ProductRating rating;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final average = rating.average;
    final label = average == null
        ? l10n.noRatingsYet
        : l10n.ratingSemantics(average.toStringAsFixed(1), rating.count);
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: average == null
            ? Text(
                l10n.noRatingsYet,
                style: BosonTypeScale.of(context).caption.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              )
            : _Rated(average: average, count: rating.count),
      ),
    );
  }
}

class _Rated extends StatelessWidget {
  const _Rated({required this.average, required this.count});

  final double average;
  final int count;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    final variant = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.star_rounded,
          size: 16,
          color: Theme.of(context).colorScheme.onSurface,
        ),
        const SizedBox(width: BosonSpacing.xs),
        Text(
          average.toStringAsFixed(1),
          style: type.caption.copyWith(
            fontWeight: FontWeight.w500,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(width: BosonSpacing.xs),
        Flexible(
          child: Text(
            '($count)',
            overflow: TextOverflow.ellipsis,
            style: type.caption.copyWith(color: variant),
          ),
        ),
      ],
    );
  }
}
