import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/domain/variant_selection.dart';
import 'package:boson/features/catalog/presentation/product_details_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Loads one product for `/product/:id` and keeps the selected axes.
///
/// The route creates and closes this cubit. [selectColor] and [selectSize]
/// store the pair [resolveVariantSelection] returns. The variant itself is
/// not stored. A second [load] while one is running returns immediately. The
/// flag is cleared in `finally`, including when the use case throws, so
/// [retry] cannot get stuck. That throw is not mapped to a [Failure].
final class ProductDetailsCubit extends Cubit<ProductDetailsState> {
  /// Starts in [ProductDetailsLoading] and loads [productId] immediately.
  ProductDetailsCubit(this._getProductDetails, {required this.productId})
    : super(const ProductDetailsLoading()) {
    unawaited(load());
  }

  final GetProductDetails _getProductDetails;

  /// Id from the route. The repository treats a non-uuid as not found.
  final String productId;

  var _inFlight = false;

  /// Loads again after a not-found or a failure.
  Future<void> retry() => load();

  /// Loads [productId]. A call that arrives while one is running returns.
  ///
  /// A found product stores the default color and size. The early return
  /// stays outside `try`, so this call's `finally` cannot clear the flag
  /// owned by the call that is already running.
  Future<void> load() async {
    if (_inFlight) {
      return;
    }
    _inFlight = true;
    try {
      if (state is! ProductDetailsLoading) {
        if (isClosed) {
          return;
        }
        emit(const ProductDetailsLoading());
      }
      final result = await _getProductDetails(productId);
      if (isClosed) {
        return;
      }
      switch (result) {
        case Ok(:final value):
          final selection = resolveVariantSelection(value.variants);
          emit(
            ProductDetailsLoaded(
              value,
              selectedColor: selection.color,
              selectedStorageOrSize: selection.storageOrSize,
            ),
          );
        case Err(failure: NotFoundFailure()):
          emit(const ProductDetailsNotFound());
        case Err(:final failure):
          emit(ProductDetailsFailure(failure));
      }
    } finally {
      _inFlight = false;
    }
  }

  /// Selects [color] when its chip is enabled.
  ///
  /// An unknown or disabled color does not emit. An enabled color keeps the
  /// current size when that pair has stock, and otherwise stores the first
  /// in-stock size of [color].
  void selectColor(String color) {
    final current = state;
    if (current is! ProductDetailsLoaded) {
      return;
    }
    if (!_optionEnabled(current.selection.colors, color)) {
      return;
    }
    final next = resolveVariantSelection(
      current.product.variants,
      color: color,
      storageOrSize: current.selectedStorageOrSize,
    );
    _emitSelection(current, next);
  }

  /// Selects [storageOrSize] when its chip is enabled for the current color.
  ///
  /// An unknown or disabled size does not emit. The color stays as it is.
  void selectSize(String storageOrSize) {
    final current = state;
    if (current is! ProductDetailsLoaded) {
      return;
    }
    if (!_optionEnabled(current.selection.sizes, storageOrSize)) {
      return;
    }
    final next = resolveVariantSelection(
      current.product.variants,
      color: current.selectedColor,
      storageOrSize: storageOrSize,
    );
    _emitSelection(current, next);
  }

  void _emitSelection(ProductDetailsLoaded current, VariantSelection next) {
    emit(
      ProductDetailsLoaded(
        current.product,
        selectedColor: next.color,
        selectedStorageOrSize: next.storageOrSize,
      ),
    );
  }

  bool _optionEnabled(List<VariantOption> options, String value) {
    for (final option in options) {
      if (option.value == value) {
        return option.isEnabled;
      }
    }
    return false;
  }
}
