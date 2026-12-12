import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_event.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Load and retry for the catalog list.
///
/// Home and a category share one instance. The slug arrives on
/// [ProductListRequested], so the constructor cannot start the query.
/// A newer request drops the previous handler's later emits. The call
/// already in flight still finishes. Load more racing a filter change is
/// a different event, and that generation id stays with search.
class ProductListBloc extends Bloc<ProductListEvent, ProductListState> {
  /// Creates a list bloc that starts idle.
  ProductListBloc({
    required GetCategories getCategories,
    required GetProducts getProducts,
  }) : super(const ProductListInitial()) {
    _getCategories = getCategories;
    _getProducts = getProducts;
    on<ProductListRequested>(_onRequested, transformer: restartable());
    on<ProductListRetried>(_onRetried);
  }

  late final GetCategories _getCategories;
  late final GetProducts _getProducts;

  Future<void> _onRequested(
    ProductListRequested event,
    Emitter<ProductListState> emit,
  ) {
    return _load(emit, categorySlug: event.categorySlug);
  }

  void _onRetried(ProductListRetried _, Emitter<ProductListState> _) {
    final current = state;
    if (current is! ProductListFailure) {
      return;
    }
    // Same stream as a destination change, so a newer request cancels it.
    add(ProductListRequested(categorySlug: current.categorySlug));
  }

  Future<void> _load(
    Emitter<ProductListState> emit, {
    required String? categorySlug,
  }) async {
    if (isClosed) {
      return;
    }
    emit(const ProductListLoading());
    final categoriesResult = await _getCategories();
    if (isClosed || emit.isDone) {
      return;
    }
    switch (categoriesResult) {
      case Err(:final failure):
        emit(ProductListFailure(failure, categorySlug: categorySlug));
      case Ok(value: final categories):
        final category = _categoryForSlug(categories, categorySlug);
        if (categorySlug != null && category == null) {
          emit(
            ProductListEmpty(
              categories: categories,
              categorySlug: categorySlug,
            ),
          );
          return;
        }
        final productsResult = await _getProducts(
          ProductListQuery(categoryId: category?.id),
        );
        if (isClosed || emit.isDone) {
          return;
        }
        switch (productsResult) {
          case Err(:final failure):
            emit(ProductListFailure(failure, categorySlug: categorySlug));
          case Ok(value: final products):
            if (products.isEmpty) {
              emit(
                ProductListEmpty(
                  categories: categories,
                  categorySlug: categorySlug,
                ),
              );
            } else {
              emit(
                ProductListLoaded(
                  categories: categories,
                  products: products,
                  categorySlug: categorySlug,
                ),
              );
            }
        }
    }
  }

  /// The category whose slug was requested, or null for Home and for a miss.
  Category? _categoryForSlug(List<Category> categories, String? slug) {
    if (slug == null) {
      return null;
    }
    for (final category in categories) {
      if (category.slug == slug) {
        return category;
      }
    }
    return null;
  }
}
