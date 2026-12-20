import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_bloc.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_event.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_state.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Heart that saves or removes one product.
///
/// Signed-in membership comes from [WishlistBloc]. A guest tap shows the
/// sign-in snackbar and does not write. The button does not open the product.
class WishlistButton extends StatelessWidget {
  /// Creates a heart for [productId] named [productName].
  const WishlistButton({
    required this.productId,
    required this.productName,
    super.key,
  });

  /// Catalog product id. Wishlist membership is product-level.
  final String productId;

  /// Display name used in the save and remove semantics labels.
  final String productName;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, authState) {
        return BlocBuilder<WishlistBloc, WishlistState>(
          builder: (context, wishlistState) {
            final signedIn = authState is Authenticated;
            final isWishlisted =
                signedIn &&
                wishlistState is WishlistReady &&
                wishlistState.wishlistedIds.contains(productId);
            final tapsIgnored =
                signedIn &&
                (wishlistState is WishlistLoading ||
                    wishlistState is WishlistInitial);
            final l10n = AppLocalizations.of(context);
            final label = isWishlisted
                ? l10n.removeFromWishlist(productName)
                : l10n.saveToWishlist(productName);
            final scheme = Theme.of(context).colorScheme;
            return Semantics(
              button: true,
              enabled: !tapsIgnored,
              label: label,
              child: ExcludeSemantics(
                child: IconButton(
                  tooltip: label,
                  onPressed: tapsIgnored ? null : () => _onPressed(context),
                  color: isWishlisted
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                  icon: Icon(
                    isWishlisted ? Icons.favorite : Icons.favorite_border,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _onPressed(BuildContext context) {
    final authState = context.read<AuthBloc>().state;
    if (authState is! Authenticated) {
      _showGuestSnackbar(context);
      return;
    }
    final wishlistState = context.read<WishlistBloc>().state;
    switch (wishlistState) {
      case WishlistLoading() || WishlistInitial():
        return;
      case WishlistLoadFailure():
        context.read<WishlistBloc>().add(
          WishlistSetRequested(productId: productId, isWishlisted: true),
        );
      case WishlistReady(:final wishlistedIds):
        context.read<WishlistBloc>().add(
          WishlistSetRequested(
            productId: productId,
            isWishlisted: !wishlistedIds.contains(productId),
          ),
        );
    }
  }

  void _showGuestSnackbar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.signInToSaveFavorites),
          action: SnackBarAction(
            label: l10n.signIn,
            onPressed: () {
              final path = GoRouterState.of(context).uri.path;
              context.go(
                Uri(
                  path: '/login',
                  queryParameters: {'redirect': path},
                ).toString(),
              );
            },
          ),
        ),
      );
  }
}
