import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/core/widgets/price_text.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_image.dart';
import 'package:flutter/material.dart';

/// Heading of one part of a checkout or order page.
class OrderSectionTitle extends StatelessWidget {
  /// Creates a heading.
  const OrderSectionTitle(this.title, {super.key});

  /// Heading text.
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: BosonTypeScale.of(context).headlineSm
          .copyWith(color: Theme.of(context).colorScheme.onSurface),
    );
  }
}

/// A label and an amount in piasters.
class OrderAmountRow extends StatelessWidget {
  /// Creates a row. [emphasize] is for the final total.
  const OrderAmountRow({
    required this.label,
    required this.amount,
    this.emphasize = false,
    super.key,
  });

  /// What the amount is for.
  final String label;

  /// Amount in piasters.
  final int amount;

  /// Shows the amount in the large price style.
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(
            label,
            style: emphasize
                ? type.titleSm.copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  )
                : type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        const SizedBox(width: BosonSpacing.md),
        if (emphasize)
          PriceText(
            formatPiasters(amount),
            style: type.priceMd.copyWith(fontSize: 24, color: scheme.onSurface),
          )
        else
          Text(
            formatPiasters(amount),
            style: type.figuresMd.copyWith(color: scheme.onSurface),
          ),
      ],
    );
  }
}

/// One product of an order, with a small photo.
class OrderProductLine extends StatelessWidget {
  /// Creates a line.
  const OrderProductLine({
    required this.imageUrl,
    required this.name,
    required this.meta,
    this.unitPrice,
    this.flag,
    this.amount,
    super.key,
  });

  /// Public photo URL, or null when there is no key.
  final String? imageUrl;

  /// Product name.
  final String name;

  /// Variant and quantity.
  final String meta;

  /// Formatted price of one piece.
  final String? unitPrice;

  /// Stock warning under the text.
  final Widget? flag;

  /// Formatted line total at the end.
  final String? amount;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final quiet = type.caption.copyWith(color: scheme.onSurfaceVariant);
    final unit = unitPrice;
    final warning = flag;
    final total = amount;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OrderThumbnail(imageUrl: imageUrl, extent: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: type.titleSm.copyWith(color: scheme.onSurface),
                ),
                const SizedBox(height: 2),
                Text(meta, style: quiet),
                if (unit != null) ...[
                  const SizedBox(height: 2),
                  Text(unit, style: quiet),
                ],
                if (warning != null) ...[
                  const SizedBox(height: BosonSpacing.xs),
                  warning,
                ],
              ],
            ),
          ),
          if (total != null) ...[
            const SizedBox(width: BosonSpacing.sm),
            PriceText(
              total,
              style: type.priceSm.copyWith(
                fontSize: 16,
                color: scheme.onSurface,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Square product photo with rounded corners.
class OrderThumbnail extends StatelessWidget {
  /// Creates a photo [extent] logical pixels wide.
  const OrderThumbnail({
    required this.imageUrl,
    required this.extent,
    super.key,
  });

  /// Public photo URL, or null when there is no key.
  final String? imageUrl;

  /// Width and height.
  final double extent;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(BosonRadii.md),
      child: SizedBox.square(
        dimension: extent,
        child: CatalogImage(url: imageUrl),
      ),
    );
  }
}
