import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_image.dart';
import 'package:flutter/material.dart';

/// The rounded surface a product photo stands on.
///
/// It has the color of the photo background, so the edge of the photo does
/// not show.
class ProductStage extends StatelessWidget {
  /// Creates a stage for [imageUrl].
  const ProductStage({
    required this.imageUrl,
    this.aspectRatio = 1,
    this.radius = BosonRadii.stage,
    this.dimmed = false,
    super.key,
  });

  /// Public photo URL, or null when the product has no key.
  final String? imageUrl;

  /// Width over height.
  final double aspectRatio;

  /// Corner radius.
  final double radius;

  /// Fades the photo of a product that cannot be bought.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final image = CatalogImage(url: imageUrl);
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: ColoredBox(
            color: Theme.of(context).colorScheme.surfaceContainer,
            child: dimmed ? Opacity(opacity: 0.5, child: image) : image,
          ),
        ),
      ),
    );
  }
}
