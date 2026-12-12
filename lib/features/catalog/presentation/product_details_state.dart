import 'package:boson/core/error/failure.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:equatable/equatable.dart';

/// What the product details screen can show before variant selection exists.
sealed class ProductDetailsState extends Equatable {
  const ProductDetailsState();

  @override
  List<Object?> get props => const [];
}

/// The product request is in flight.
final class ProductDetailsLoading extends ProductDetailsState {
  /// Creates the loading state.
  const ProductDetailsLoading();
}

/// The product and its active variants.
final class ProductDetailsLoaded extends ProductDetailsState {
  /// Creates a loaded state for [product].
  const ProductDetailsLoaded(this.product);

  /// Active product. Variants are already on it.
  final Product product;

  @override
  List<Object?> get props => [product];
}

/// The id is missing, inactive, or not a uuid.
final class ProductDetailsNotFound extends ProductDetailsState {
  /// Creates the not-found state.
  const ProductDetailsNotFound();
}

/// The load failed for a reason other than not found.
final class ProductDetailsFailure extends ProductDetailsState {
  /// Creates a failure state for [failure].
  const ProductDetailsFailure(this.failure);

  /// Typed failure from the use case.
  final Failure failure;

  @override
  List<Object?> get props => [failure];
}
