import 'package:boson/core/error/failure.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/variant_selection.dart';
import 'package:equatable/equatable.dart';

/// What the product details screen can show.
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

/// The loaded product and the selected color and size.
///
/// The axes come from [resolveVariantSelection]. [selection] derives the
/// variant from them. The variant is not a field.
final class ProductDetailsLoaded extends ProductDetailsState {
  /// Creates a loaded state for [product].
  ///
  /// Null axes are the empty-variant result. A product that has variants
  /// stores the resolved pair instead.
  const ProductDetailsLoaded(
    this.product, {
    this.selectedColor,
    this.selectedStorageOrSize,
  });

  /// Active product. Variants are already on it.
  final Product product;

  /// Resolved color, or null when that axis is absent.
  final String? selectedColor;

  /// Resolved storage or size, or null when that axis is absent.
  final String? selectedStorageOrSize;

  /// Resolved variant and chips for the stored axes.
  VariantSelection get selection => resolveVariantSelection(
    product.variants,
    color: selectedColor,
    storageOrSize: selectedStorageOrSize,
  );

  @override
  List<Object?> get props => [product, selectedColor, selectedStorageOrSize];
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
