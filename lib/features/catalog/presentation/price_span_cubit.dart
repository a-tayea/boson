import 'dart:async';

import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/price_span.dart';
import 'package:boson/features/catalog/presentation/price_span_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Loads the slider domain once per open sheet, and again when the draft
/// category changes.
///
/// The read uses [GetProducts] with no limit, no price bounds, no
/// in-stock predicate, and no rating predicate. A newer [load] drops
/// the older result. The sheet closes this cubit.
final class PriceSpanCubit extends Cubit<PriceSpanState> {
  /// Starts the first read for [categoryId].
  ///
  /// The search text is the text committed when the sheet opened. It does
  /// not change for the life of this cubit.
  PriceSpanCubit(
    this._getProducts,
    this._searchText, {
    required String? categoryId,
  }) : super(const PriceSpanLoading()) {
    unawaited(load(categoryId: categoryId));
  }

  final GetProducts _getProducts;
  final String _searchText;

  String? _categoryId;
  var _generation = 0;

  /// Repeats the latest category.
  Future<void> retry() => load(categoryId: _categoryId);

  /// Loads the span for [categoryId].
  ///
  /// The search text stays the text that was committed when the sheet opened.
  Future<void> load({required String? categoryId}) async {
    final generation = ++_generation;
    _categoryId = categoryId;
    if (isClosed) {
      return;
    }
    if (state is! PriceSpanLoading) {
      emit(const PriceSpanLoading());
    }
    final result = await _getProducts(
      ProductListQuery(
        categoryId: categoryId,
        limit: null,
        searchText: _searchText,
      ),
    );
    if (isClosed || generation != _generation) {
      return;
    }
    switch (result) {
      case Err():
        emit(const PriceSpanFailure());
      case Ok(:final value):
        final span = priceSpanFromListings(value);
        if (span == null) {
          emit(const PriceSpanEmpty());
        } else {
          emit(PriceSpanReady(span));
        }
    }
  }
}
