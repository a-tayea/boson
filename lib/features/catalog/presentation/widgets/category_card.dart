import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/widgets/boson_glyph.dart';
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
    final radius = BorderRadius.circular(18);
    return Material(
      color: scheme.surfaceContainer,
      borderRadius: radius,
      child: InkWell(
        onTap: onOpen,
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 124),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 10, 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BosonGlyph(
                  _glyphFor(category.slug),
                  size: 50,
                  strokeWidth: 1.4,
                ),
                const SizedBox(height: BosonSpacing.sm),
                Text(
                  category.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: type.labelMd.copyWith(color: scheme.onSurface),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Seed slugs have their own drawing. Any later slug gets one fallback.
BosonGlyphs _glyphFor(String slug) {
  return switch (slug) {
    'phones' => BosonGlyphs.phone,
    'tablets' => BosonGlyphs.tablet,
    'appliances' => BosonGlyphs.appliance,
    _ => BosonGlyphs.parcel,
  };
}
