import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Empty wishlist. Explore catalog returns to Home.
class WishlistEmpty extends StatelessWidget {
  /// Creates the empty state.
  const WishlistEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.pageMargin),
        child: Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsetsDirectional.all(BosonSpacing.xxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(
                    dimension: 56,
                    child: Icon(
                      Icons.favorite_border,
                      size: 28,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: BosonSpacing.lg),
                Text(
                  l10n.wishlistEmptyTitle,
                  textAlign: TextAlign.center,
                  style: type.headlineSm.copyWith(color: scheme.onSurface),
                ),
                const SizedBox(height: BosonSpacing.sm),
                Text(
                  l10n.wishlistEmptyBody,
                  textAlign: TextAlign.center,
                  style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: BosonSpacing.lg),
                FilledButton(
                  onPressed: () => context.go('/'),
                  child: Text(l10n.exploreCatalog),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
