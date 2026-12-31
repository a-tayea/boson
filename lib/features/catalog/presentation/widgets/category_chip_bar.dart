import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/widgets/boson_option_pill.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:flutter/material.dart';

/// Horizontal category chips. The selected chip is the route slug.
class CategoryChipBar extends StatelessWidget {
  /// Creates chips for [categories].
  const CategoryChipBar({
    required this.categories,
    required this.selectedSlug,
    required this.onSelected,
    super.key,
  });

  /// Categories in insert order.
  final List<Category> categories;

  /// Slug of the current route.
  final String selectedSlug;

  /// Opens another category. The current slug is not sent again.
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.textScalerOf(context)
        .scale(BosonSpacing.touchTarget);
    return SizedBox(
      height: height < BosonSpacing.touchTarget
          ? BosonSpacing.touchTarget
          : height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: BosonSpacing.pageMargin,
        ),
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: BosonSpacing.sm),
        itemBuilder: (context, index) {
          final category = categories[index];
          final selected = category.slug == selectedSlug;
          return BosonOptionPill(
            label: category.name,
            selected: selected,
            onPressed: selected ? null : () => onSelected(category.slug),
          );
        },
      ),
    );
  }
}
