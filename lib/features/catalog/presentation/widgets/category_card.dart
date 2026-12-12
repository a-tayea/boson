import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:flutter/material.dart';

/// A home category tile. The name comes from the row, not a hard-coded list.
class CategoryCard extends StatelessWidget {
  /// Creates a card that opens [category].
  const CategoryCard({required this.category, required this.onOpen, super.key});

  /// Category to show.
  final Category category;

  /// Opens `/category/<slug>`.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: BosonSpacing.sm,
            vertical: BosonSpacing.md,
          ),
          child: Column(
            children: [
              ExcludeSemantics(child: Icon(_iconFor(category.slug), size: 22)),
              const SizedBox(height: BosonSpacing.sm),
              Text(
                category.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: type.labelMd.copyWith(color: scheme.onSurface),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Seed slugs use the design's icons. Any later slug gets one fallback.
IconData _iconFor(String slug) {
  return switch (slug) {
    'phones' => Icons.smartphone,
    'tablets' => Icons.tablet_mac,
    'appliances' => Icons.kitchen,
    _ => Icons.devices_other,
  };
}
