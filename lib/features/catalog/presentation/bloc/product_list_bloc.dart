import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/domain/catalog_filters.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';
import 'package:boson/features/catalog/domain/product_list_sort.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_event.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Rows kept from one fetch. The read asks for one more row than this.
const catalogPageSize = 8;

/// How long a search of two or more characters waits before its own reload.
///
/// The trimmed text is stored when the event is delivered. Shorter text does
/// not wait. A newer search cancels this wait. A filter, sort, clear, or
/// category request moves the generation and skips this reload. That request
/// loads the text already stored.
const catalogSearchDebounce = Duration(milliseconds: 350);

/// Search, filters, sort, and paging for one catalog list.
///
/// Home and a category share one instance. Search is a second subclass so
/// the two screens do not share state. [locksHomeSort] keeps Home on newest.
class ProductListBloc extends Bloc<ProductListEvent, ProductListState> {
  /// Creates a list bloc that starts idle.
  ProductListBloc({
    required GetCategories getCategories,
    required GetProducts getProducts,
    this._locksHomeSort = false,
  }) : super(const ProductListInitial()) {
    _getCategories = getCategories;
    _getProducts = getProducts;
    on<ProductListRequested>(_onRequested, transformer: restartable());
    on<ProductListRetried>(_onRetried, transformer: restartable());
    on<ProductListRefreshRequested>(_onRefresh);
    on<ProductListSearchChanged>(_onSearch);
    on<ProductListFiltersChanged>(
      _onFiltersChanged,
      transformer: restartable(),
    );
    on<ProductListFiltersCleared>(
      _onFiltersCleared,
      transformer: restartable(),
    );
    on<ProductListSortChanged>(_onSortChanged, transformer: restartable());
    on<ProductListLoadMore>(_onLoadMore);
  }

  late final GetCategories _getCategories;
  late final GetProducts _getProducts;
  final bool _locksHomeSort;

  String? _categorySlug;
  String _searchQuery = '';
  CatalogFilters _filters = CatalogFilters.empty;
  ProductListSort _sort = ProductListSort.newest;

  /// Moves only when a replacement request is accepted.
  ///
  /// A search still waiting does not move it. Load more does not move it.
  /// `restartable` cannot see a different event type, and it does not cancel
  /// the HTTP call, so this counter is what drops that work.
  int _generation = 0;

  /// A second load-more returns while one fetch is still running.
  ///
  /// `droppable()` would do that, but its cancel waits on the event
  /// subscription while [Bloc.close] is delivering done on that same
  /// subscription, so close never finishes. This flag is set before the
  /// first await, and the next handler cannot start until then.
  var _isLoadingMore = false;

  /// Invalidates an in-flight load-more without waiting for that request.
  ///
  /// Refresh bumps this so the stale handler cannot clear a later page's
  /// flag, and so a new load-more can start after refresh settles.
  var _loadMoreToken = 0;

  /// A second refresh returns while one reload is still running.
  ///
  /// Same close constraint as [_isLoadingMore]: the flag is set before the
  /// first await.
  var _isRefreshing = false;

  /// The search wait. Completing it lets that handler return.
  ///
  /// A newer search, an accepted replacement, and [close] complete it. The
  /// timer alone is not enough: [close] would wait on the handler, and a
  /// widget test never advances the timer.
  Timer? _searchTimer;
  Completer<void>? _searchWait;

  /// Ends a search wait so [close] is not stuck on a timer the test never
  /// advances, and so a replacement can move the generation first.
  @override
  Future<void> close() {
    _searchTimer?.cancel();
    _releaseSearchWait();
    return super.close();
  }

  void _releaseSearchWait() {
    _searchTimer?.cancel();
    _searchTimer = null;
    final pending = _searchWait;
    // Drop the gate before completing it. The handler then sees it was
    // replaced and does not load. A newer search installs its own gate
    // after this returns.
    _searchWait = null;
    if (pending != null && !pending.isCompleted) {
      pending.complete();
    }
  }

  Future<void> _onRequested(
    ProductListRequested event,
    Emitter<ProductListState> emit,
  ) {
    _categorySlug = event.categorySlug;
    if (event.categorySlug == null) {
      _searchQuery = '';
      _filters = CatalogFilters.empty;
      _sort = ProductListSort.newest;
    }
    return _loadReplacing(emit);
  }

  Future<void> _onRetried(
    ProductListRetried _,
    Emitter<ProductListState> emit,
  ) {
    final current = state;
    if (current is ProductListFailure) {
      _categorySlug = current.categorySlug;
      _searchQuery = current.searchQuery;
      _filters = current.filters;
      _sort = current.sort;
      return _loadReplacing(emit);
    }
    if (current is ProductListLoadMoreFailure) {
      add(const ProductListLoadMore());
    }
    return Future<void>.value();
  }

  Future<void> _onRefresh(
    ProductListRefreshRequested _,
    Emitter<ProductListState> emit,
  ) async {
    // Load-more may still be in flight. Refresh moves the generation, so
    // that page is dropped and the first page reloads in place.
    if (_isRefreshing) {
      return;
    }
    final current = state;
    if (current is! ProductListLoaded &&
        current is! ProductListEmpty &&
        current is! ProductListLoadMoreFailure &&
        current is! ProductListLoadingMore) {
      return;
    }
    _isRefreshing = true;
    // Drop the in-flight page now. Its finally must not own the flag.
    _loadMoreToken++;
    _isLoadingMore = false;
    try {
      _releaseSearchWait();
      final generation = ++_generation;
      final categorySlug = _categorySlug;
      final searchQuery = _searchQuery;
      final filters = _filters;
      final sort = _sort;
      emit(_refreshingCopy(current, generation));
      final categoriesResult = await _getCategories();
      if (!_isCurrent(generation, emit)) {
        return;
      }
      switch (categoriesResult) {
        case Err(:final failure):
          emit(_refreshFailedCopy(current, generation, failure));
        case Ok(value: final categories):
          final category = _categoryForSlug(categories, categorySlug);
          if (categorySlug != null && category == null) {
            emit(
              ProductListEmpty(
                categories: categories,
                categorySlug: categorySlug,
                searchQuery: searchQuery,
                filters: filters,
                sort: sort,
                generation: generation,
              ),
            );
            return;
          }
          final productsResult = await _getProducts(
            _query(
              routeCategoryId: category?.id,
              offset: 0,
              searchQuery: searchQuery,
              filters: filters,
              sort: sort,
            ),
          );
          if (!_isCurrent(generation, emit)) {
            return;
          }
          switch (productsResult) {
            case Err(:final failure):
              emit(_refreshFailedCopy(current, generation, failure));
            case Ok(value: final products):
              final page = _keepPage(products);
              if (page.rows.isEmpty) {
                emit(
                  ProductListEmpty(
                    categories: categories,
                    categorySlug: categorySlug,
                    searchQuery: searchQuery,
                    filters: filters,
                    sort: sort,
                    generation: generation,
                  ),
                );
              } else {
                emit(
                  ProductListLoaded(
                    categories: categories,
                    products: page.rows,
                    categorySlug: categorySlug,
                    searchQuery: searchQuery,
                    filters: filters,
                    sort: sort,
                    hasMore: page.hasMore,
                    generation: generation,
                  ),
                );
              }
          }
      }
    } finally {
      _isRefreshing = false;
    }
  }

  ProductListState _refreshingCopy(ProductListState current, int generation) {
    return switch (current) {
      ProductListLoaded() => ProductListLoaded(
        categories: current.categories,
        products: current.products,
        categorySlug: current.categorySlug,
        searchQuery: current.searchQuery,
        filters: current.filters,
        sort: current.sort,
        hasMore: current.hasMore,
        generation: generation,
        refreshing: true,
      ),
      ProductListEmpty() => ProductListEmpty(
        categories: current.categories,
        categorySlug: current.categorySlug,
        searchQuery: current.searchQuery,
        filters: current.filters,
        sort: current.sort,
        generation: generation,
        refreshing: true,
      ),
      ProductListLoadMoreFailure() => ProductListLoadMoreFailure(
        current.failure,
        categories: current.categories,
        products: current.products,
        categorySlug: current.categorySlug,
        searchQuery: current.searchQuery,
        filters: current.filters,
        sort: current.sort,
        hasMore: current.hasMore,
        generation: generation,
        refreshing: true,
      ),
      ProductListLoadingMore() => ProductListLoaded(
        categories: current.categories,
        products: current.products,
        categorySlug: current.categorySlug,
        searchQuery: current.searchQuery,
        filters: current.filters,
        sort: current.sort,
        hasMore: current.hasMore,
        generation: generation,
        refreshing: true,
      ),
      _ => current,
    };
  }

  ProductListState _refreshFailedCopy(
    ProductListState current,
    int generation,
    Failure failure,
  ) {
    return switch (current) {
      ProductListLoaded() => ProductListLoaded(
        categories: current.categories,
        products: current.products,
        categorySlug: current.categorySlug,
        searchQuery: current.searchQuery,
        filters: current.filters,
        sort: current.sort,
        hasMore: current.hasMore,
        generation: generation,
        refreshFailure: failure,
      ),
      ProductListEmpty() => ProductListEmpty(
        categories: current.categories,
        categorySlug: current.categorySlug,
        searchQuery: current.searchQuery,
        filters: current.filters,
        sort: current.sort,
        generation: generation,
        refreshFailure: failure,
      ),
      ProductListLoadMoreFailure() => ProductListLoadMoreFailure(
        current.failure,
        categories: current.categories,
        products: current.products,
        categorySlug: current.categorySlug,
        searchQuery: current.searchQuery,
        filters: current.filters,
        sort: current.sort,
        hasMore: current.hasMore,
        generation: generation,
        refreshFailure: failure,
      ),
      ProductListLoadingMore() => ProductListLoaded(
        categories: current.categories,
        products: current.products,
        categorySlug: current.categorySlug,
        searchQuery: current.searchQuery,
        filters: current.filters,
        sort: current.sort,
        hasMore: current.hasMore,
        generation: generation,
        refreshFailure: failure,
      ),
      _ => current,
    };
  }

  Future<void> _onSearch(
    ProductListSearchChanged event,
    Emitter<ProductListState> emit,
  ) async {
    _releaseSearchWait();
    final trimmed = event.query.trim();
    // Store before the wait. A filter, sort, or clear during the wait loads
    // this text instead of the previous query. The wait still gates this
    // handler's own reload.
    _searchQuery = trimmed;
    final seen = event.seenGeneration ?? _generation;
    if (trimmed.length >= 2) {
      final gate = Completer<void>();
      _searchWait = gate;
      _searchTimer = Timer(catalogSearchDebounce, () {
        if (!gate.isCompleted) {
          gate.complete();
        }
      });
      await gate.future;
      // A newer search, a replacement, or close already took this gate.
      if (!identical(_searchWait, gate)) {
        return;
      }
      _searchWait = null;
      if (emit.isDone || seen != _generation) {
        return;
      }
    }
    if (emit.isDone || seen != _generation) {
      return;
    }
    await _loadReplacing(emit);
  }

  Future<void> _onFiltersChanged(
    ProductListFiltersChanged event,
    Emitter<ProductListState> emit,
  ) {
    _filters = event.filters;
    return _loadReplacing(emit);
  }

  Future<void> _onFiltersCleared(
    ProductListFiltersCleared _,
    Emitter<ProductListState> emit,
  ) {
    _filters = CatalogFilters.empty;
    return _loadReplacing(emit);
  }

  Future<void> _onSortChanged(
    ProductListSortChanged event,
    Emitter<ProductListState> emit,
  ) {
    if (_locksHomeSort && _categorySlug == null) {
      return Future<void>.value();
    }
    if (_sort == event.sort) {
      return Future<void>.value();
    }
    _sort = event.sort;
    return _loadReplacing(emit);
  }

  Future<void> _onLoadMore(
    ProductListLoadMore _,
    Emitter<ProductListState> emit,
  ) async {
    final current = state;
    final List<Category> categories;
    final List<ProductListing> products;
    if (current is ProductListLoaded &&
        current.hasMore &&
        !current.refreshing) {
      categories = current.categories;
      products = current.products;
    } else if (current is ProductListLoadMoreFailure &&
        current.hasMore &&
        !current.refreshing) {
      categories = current.categories;
      products = current.products;
    } else {
      return;
    }
    if (_isLoadingMore || _isRefreshing) {
      return;
    }
    _isLoadingMore = true;
    final loadMoreToken = ++_loadMoreToken;
    try {
      final generation = _generation;
      final categorySlug = _categorySlug;
      final searchQuery = _searchQuery;
      final filters = _filters;
      final sort = _sort;
      emit(
        ProductListLoadingMore(
          categories: categories,
          products: products,
          categorySlug: categorySlug,
          searchQuery: searchQuery,
          filters: filters,
          sort: sort,
          hasMore: true,
          generation: generation,
        ),
      );
      final category = _categoryForSlug(categories, categorySlug);
      if (categorySlug != null && category == null) {
        return;
      }
      final result = await _getProducts(
        _query(
          routeCategoryId: category?.id,
          offset: products.length,
          searchQuery: searchQuery,
          filters: filters,
          sort: sort,
        ),
      );
      if (!_isCurrent(generation, emit)) {
        return;
      }
      switch (result) {
        case Err(:final failure):
          emit(
            ProductListLoadMoreFailure(
              failure,
              categories: categories,
              products: products,
              categorySlug: categorySlug,
              searchQuery: searchQuery,
              filters: filters,
              sort: sort,
              hasMore: true,
              generation: generation,
            ),
          );
        case Ok(:final value):
          final page = _keepPage(value);
          emit(
            ProductListLoaded(
              categories: categories,
              products: [...products, ...page.rows],
              categorySlug: categorySlug,
              searchQuery: searchQuery,
              filters: filters,
              sort: sort,
              hasMore: page.hasMore,
              generation: generation,
            ),
          );
      }
    } finally {
      if (loadMoreToken == _loadMoreToken) {
        _isLoadingMore = false;
      }
    }
  }

  /// Loads the first page for the fields already stored on this bloc.
  ///
  /// Increments [_generation] before any await. After each await the result
  /// is emitted only when that generation is still current, so a slower
  /// category, search, filter, or sort cannot overwrite a newer one.
  Future<void> _loadReplacing(Emitter<ProductListState> emit) async {
    _releaseSearchWait();
    final generation = ++_generation;
    final categorySlug = _categorySlug;
    final searchQuery = _searchQuery;
    final filters = _filters;
    final sort = _sort;
    if (isClosed) {
      return;
    }
    emit(ProductListLoading(generation: generation));
    final categoriesResult = await _getCategories();
    if (!_isCurrent(generation, emit)) {
      return;
    }
    switch (categoriesResult) {
      case Err(:final failure):
        emit(
          ProductListFailure(
            failure,
            categorySlug: categorySlug,
            searchQuery: searchQuery,
            filters: filters,
            sort: sort,
            generation: generation,
          ),
        );
      case Ok(value: final categories):
        final category = _categoryForSlug(categories, categorySlug);
        if (categorySlug != null && category == null) {
          emit(
            ProductListEmpty(
              categories: categories,
              categorySlug: categorySlug,
              searchQuery: searchQuery,
              filters: filters,
              sort: sort,
              generation: generation,
            ),
          );
          return;
        }
        final productsResult = await _getProducts(
          _query(
            routeCategoryId: category?.id,
            offset: 0,
            searchQuery: searchQuery,
            filters: filters,
            sort: sort,
          ),
        );
        if (!_isCurrent(generation, emit)) {
          return;
        }
        switch (productsResult) {
          case Err(:final failure):
            emit(
              ProductListFailure(
                failure,
                categorySlug: categorySlug,
                searchQuery: searchQuery,
                filters: filters,
                sort: sort,
                generation: generation,
              ),
            );
          case Ok(value: final products):
            final page = _keepPage(products);
            if (page.rows.isEmpty) {
              emit(
                ProductListEmpty(
                  categories: categories,
                  categorySlug: categorySlug,
                  searchQuery: searchQuery,
                  filters: filters,
                  sort: sort,
                  generation: generation,
                ),
              );
            } else {
              emit(
                ProductListLoaded(
                  categories: categories,
                  products: page.rows,
                  categorySlug: categorySlug,
                  searchQuery: searchQuery,
                  filters: filters,
                  sort: sort,
                  hasMore: page.hasMore,
                  generation: generation,
                ),
              );
            }
        }
    }
  }

  ProductListQuery _query({
    required String? routeCategoryId,
    required int offset,
    required String searchQuery,
    required CatalogFilters filters,
    required ProductListSort sort,
  }) {
    return ProductListQuery(
      categoryId: routeCategoryId ?? filters.categoryId,
      limit: catalogPageSize + 1,
      offset: offset,
      searchText: searchQuery,
      filters: filters,
      sort: sort,
    );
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

  /// Drops the lookahead row. [hasMore] is whether that row was present.
  ({List<ProductListing> rows, bool hasMore}) _keepPage(
    List<ProductListing> fetched,
  ) {
    if (fetched.length <= catalogPageSize) {
      return (rows: fetched, hasMore: false);
    }
    return (rows: fetched.sublist(0, catalogPageSize), hasMore: true);
  }

  bool _isCurrent(int generation, Emitter<ProductListState> emit) {
    return !isClosed && !emit.isDone && generation == _generation;
  }
}
