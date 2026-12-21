import 'package:boson/features/cart/domain/entities/cart_line_seed.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/cart/presentation/bloc/cart_event.dart';
import 'package:boson/features/cart/presentation/bloc/cart_state.dart';
import 'package:boson/features/catalog/domain/entities/product_variant.dart';
import 'package:boson/features/catalog/presentation/pages/product_details_page.dart';
import 'package:boson/features/catalog/presentation/product_details_cubit.dart';
import 'package:boson/features/catalog/presentation/product_details_state.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Product route. Wires Add to cart to [CartBloc] for guests and signed-in users.
class ProductDetailsEntry extends StatelessWidget {
  /// Creates the entry for [productId] from the route.
  const ProductDetailsEntry({required this.productId, super.key});

  /// Product id from `/product/:id`.
  final String productId;

  @override
  Widget build(BuildContext context) {
    return BlocListener<CartBloc, CartState>(
      listenWhen: _capJustReached,
      listener: (context, state) => _showGuestLineCap(context),
      child: BlocBuilder<CartBloc, CartState>(
        buildWhen: _addEnableChanged,
        builder: (context, state) {
          final frozen = state is CartReady && state.needsLocalClear;
          return ProductDetailsPage(
            onAddToCart: frozen
                ? null
                : (variantId, quantity) {
                    _onAddToCart(context, variantId, quantity);
                  },
          );
        },
      ),
    );
  }

  void _onAddToCart(BuildContext context, String variantId, int quantity) {
    final detailsState = context.read<ProductDetailsCubit>().state;
    if (detailsState is! ProductDetailsLoaded) {
      return;
    }
    final variant = _findVariant(detailsState, variantId);
    if (variant == null) {
      return;
    }
    final product = detailsState.product;
    final cartState = context.read<CartBloc>().state;
    // A second 51st add leaves CartReady unchanged, so the listener does
    // not run again. The latch already means this distinct add will be refused.
    if (_repeatGuestLineCap(cartState, variantId)) {
      _showGuestLineCap(context);
    }
    context.read<CartBloc>().add(
      CartAddRequested(
        variantId: variantId,
        quantity: quantity,
        seed: CartLineSeed(
          productId: product.id,
          unitPricePiasters: variant.pricePiasters,
          name: product.name,
          color: variant.color,
          storageOrSize: variant.storageOrSize,
          thumbnailPath: variant.thumbnailPath,
          stock: variant.stock,
        ),
      ),
    );
  }

  ProductVariant? _findVariant(ProductDetailsLoaded loaded, String variantId) {
    for (final variant in loaded.product.variants) {
      if (variant.id == variantId) {
        return variant;
      }
    }
    return null;
  }
}

void _showGuestLineCap(BuildContext context) {
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).cartGuestLineCap)),
    );
}

bool _repeatGuestLineCap(CartState state, String variantId) {
  if (state is! CartReady || !state.guestLineCapReached) {
    return false;
  }
  for (final line in state.displayed) {
    if (line.variantId == variantId) {
      return false;
    }
  }
  return true;
}

bool _capJustReached(CartState previous, CartState current) {
  final wasReached = previous is CartReady && previous.guestLineCapReached;
  final isReached = current is CartReady && current.guestLineCapReached;
  return !wasReached && isReached;
}

bool _addEnableChanged(CartState previous, CartState current) {
  final wasFrozen = previous is CartReady && previous.needsLocalClear;
  final isFrozen = current is CartReady && current.needsLocalClear;
  return wasFrozen != isFrozen;
}
