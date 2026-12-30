import 'package:boson/core/widgets/boson_glyph.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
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
    return CatalogFeedback(
      glyph: BosonGlyphs.heart,
      title: l10n.wishlistEmptyTitle,
      body: l10n.wishlistEmptyBody,
      actionLabel: l10n.exploreCatalog,
      onAction: () => context.go('/'),
    );
  }
}
