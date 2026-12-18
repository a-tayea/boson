import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/cart/domain/entities/cart_line_seed.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/cart/presentation/bloc/cart_event.dart';
import 'package:boson/features/catalog/domain/entities/product_variant.dart';
import 'package:boson/features/catalog/presentation/pages/product_details_page.dart';
import 'package:boson/features/catalog/presentation/product_details_cubit.dart';
import 'package:boson/features/catalog/presentation/product_details_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Product route. Wires Add to cart to [CartBloc] or login for guests.
class ProductDetailsEntry extends StatelessWidget {
  /// Creates the entry for [productId] from the route.
  const ProductDetailsEntry({required this.productId, super.key});

  /// Product id from `/product/:id`.
  final String productId;

  @override
  Widget build(BuildContext context) {
    return ProductDetailsPage(
      onAddToCart: (variantId, quantity) {
        _onAddToCart(context, variantId, quantity);
      },
    );
  }

  void _onAddToCart(BuildContext context, String variantId, int quantity) {
    final authState = context.read<AuthBloc>().state;
    if (authState is! Authenticated) {
      context.go(
        Uri(
          path: '/login',
          queryParameters: {'redirect': '/product/$productId'},
        ).toString(),
      );
      return;
    }
    final detailsState = context.read<ProductDetailsCubit>().state;
    if (detailsState is! ProductDetailsLoaded) {
      return;
    }
    final variant = _findVariant(detailsState, variantId);
    if (variant == null) {
      return;
    }
    final product = detailsState.product;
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
