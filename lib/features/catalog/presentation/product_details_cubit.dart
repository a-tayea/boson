import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/product_details_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Loads one product for `/product/:id`.
///
/// The route creates and closes this cubit. Variant selection is a later
/// milestone. A second [load] while one is running returns immediately. The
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
  /// The early return stays outside `try`, so this call's `finally` cannot
  /// clear the flag owned by the call that is already running.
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
          emit(ProductDetailsLoaded(value));
        case Err(failure: NotFoundFailure()):
          emit(const ProductDetailsNotFound());
        case Err(:final failure):
          emit(ProductDetailsFailure(failure));
      }
    } finally {
      _inFlight = false;
    }
  }
}
