import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/wishlist/domain/use_cases/wishlist_use_cases.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_event.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Authenticated wishlist ids, list sync, and per-product writes.
///
/// `sequential()` would stall other products. Bare `concurrent()` would let
/// two writes for the same product race. Each product keeps a desired value,
/// a confirmed value, one in-flight write, and a generation id. The in-flight
/// flag is set before the first await.
///
/// A set that arrives before the first successful load is held and applied
/// after that load. A failed first load drops those held sets. A later set
/// retries the load.
final class WishlistBloc extends Bloc<WishlistEvent, WishlistState> {
  /// Starts at [WishlistInitial]. Auth dispatches the load.
  WishlistBloc({
    required GetWishlistProductIds getWishlistProductIds,
    required SetWishlistItem setWishlistItem,
    required GetListingsByIds getListingsByIds,
  }) : super(const WishlistInitial()) {
    _getWishlistProductIds = getWishlistProductIds;
    _setWishlistItem = setWishlistItem;
    _getListingsByIds = getListingsByIds;
    on<WishlistLoadRequested>(_onLoad);
    on<WishlistListRequested>(_onList);
    on<WishlistSetRequested>(_onSet, transformer: concurrent());
    on<WishlistResetRequested>(_onReset, transformer: concurrent());
  }

  late final GetWishlistProductIds _getWishlistProductIds;
  late final SetWishlistItem _setWishlistItem;
  late final GetListingsByIds _getListingsByIds;

  /// Bumped on reset and when a newer id load supersedes one in flight.
  var _epoch = 0;

  /// Bumped on every accepted list read so a late listing response is dropped.
  var _listGeneration = 0;

  final Map<String, _ProductSync> _products = {};
  final List<String> _orderedIds = [];
  final List<String> _confirmedOrderedIds = [];
  final Map<String, ProductListing> _listings = {};
  final List<ProductListing> _displayedProducts = [];
  final List<WishlistSetRequested> _heldSets = [];

  var _listStatus = WishlistListStatus.idle;
  Failure? _listFailure;
  Failure? _mutationFailure;
  var _mutationErrorId = 0;
  var _loadErrorId = 0;
  var _loadInFlight = false;
  var _pendingList = false;

  Future<void> _onLoad(
    WishlistLoadRequested event,
    Emitter<WishlistState> emit,
  ) async {
    if (state is WishlistReady || _loadInFlight) {
      return;
    }
    await _loadIds(emit, showLoading: true);
  }

  Future<void> _onList(
    WishlistListRequested event,
    Emitter<WishlistState> emit,
  ) async {
    if (state is WishlistInitial) {
      return;
    }
    if (state is WishlistLoading || _loadInFlight) {
      _pendingList = true;
      return;
    }
    if (state is WishlistLoadFailure) {
      final loaded = await _loadIds(emit, showLoading: true);
      if (!loaded) {
        return;
      }
    }
    await _loadList(emit);
  }

  Future<void> _onSet(
    WishlistSetRequested event,
    Emitter<WishlistState> emit,
  ) async {
    if (state is WishlistInitial) {
      return;
    }
    if (state is WishlistLoading ||
        (state is WishlistLoadFailure && _loadInFlight)) {
      _heldSets.add(event);
      return;
    }
    if (state is WishlistLoadFailure) {
      _heldSets.add(event);
      await _loadIds(emit, showLoading: false);
      return;
    }
    if (state is! WishlistReady) {
      return;
    }
    await _applySet(event, emit);
  }

  void _onReset(WishlistResetRequested event, Emitter<WishlistState> emit) {
    _epoch++;
    _listGeneration++;
    _clearSession();
    emit(const WishlistInitial());
  }

  Future<bool> _loadIds(
    Emitter<WishlistState> emit, {
    required bool showLoading,
  }) async {
    _loadInFlight = true;
    _epoch++;
    final epoch = _epoch;
    if (showLoading) {
      emit(const WishlistLoading());
    }
    final result = await _getWishlistProductIds();
    if (_dropped(epoch, emit)) {
      _loadInFlight = false;
      return false;
    }
    switch (result) {
      case Ok(:final value):
        _acceptIds(value);
        _foldHeldSets();
        _emitReady(emit);
        _loadInFlight = false;
        await _flushStartedWrites(emit, epoch);
        if (_pendingList && !_dropped(epoch, emit)) {
          _pendingList = false;
          await _loadList(emit);
        }
        return true;
      case Err(:final failure):
        _heldSets.clear();
        _pendingList = false;
        _loadInFlight = false;
        _loadErrorId++;
        emit(WishlistLoadFailure(failure, errorId: _loadErrorId));
        return false;
    }
  }

  Future<void> _loadList(Emitter<WishlistState> emit) async {
    if (state is! WishlistReady) {
      return;
    }
    final epoch = _epoch;
    final generation = ++_listGeneration;
    _listStatus = WishlistListStatus.loading;
    _listFailure = null;
    _emitReady(emit);

    final idsResult = await _getWishlistProductIds();
    if (_listDropped(epoch, generation, emit)) {
      return;
    }
    switch (idsResult) {
      case Ok(:final value):
        _acceptReloadedIds(value);
        _emitReady(emit);
      case Err(:final failure):
        _listStatus = WishlistListStatus.failure;
        _listFailure = failure;
        _emitReady(emit);
        return;
    }

    final listingsResult = await _getListingsByIds(
      List<String>.of(_orderedIds),
    );
    if (_listDropped(epoch, generation, emit)) {
      return;
    }
    switch (listingsResult) {
      case Ok(:final value):
        _rememberListings(value);
        _listStatus = WishlistListStatus.ready;
        _listFailure = null;
        _rebuildDisplayed();
        _emitReady(emit);
      case Err(:final failure):
        _listStatus = WishlistListStatus.failure;
        _listFailure = failure;
        _emitReady(emit);
    }
  }

  Future<void> _applySet(
    WishlistSetRequested event,
    Emitter<WishlistState> emit,
  ) async {
    final epoch = _epoch;
    final sync = _products.putIfAbsent(
      event.productId,
      () => _ProductSync(confirmed: false),
    );
    if (sync.desired == event.isWishlisted &&
        !sync.inFlight &&
        sync.confirmed == event.isWishlisted) {
      return;
    }
    sync.desired = event.isWishlisted;
    _applyOptimistic(event.productId, event.isWishlisted);
    _emitReady(emit);

    final drain = sync.inFlight
        ? Future<void>.value()
        : _drainProduct(event.productId, emit, epoch);
    if (event.isWishlisted && _listShowsProducts) {
      await _fetchAddedListing(event.productId, epoch, emit);
    }
    await drain;
  }

  Future<void> _flushStartedWrites(
    Emitter<WishlistState> emit,
    int epoch,
  ) async {
    final pending = <String>[];
    for (final entry in _products.entries) {
      if (entry.value.desired != entry.value.confirmed &&
          !entry.value.inFlight) {
        pending.add(entry.key);
      }
    }
    await Future.wait([
      for (final productId in pending) _drainProduct(productId, emit, epoch),
    ]);
  }

  Future<void> _drainProduct(
    String productId,
    Emitter<WishlistState> emit,
    int epoch,
  ) async {
    final sync = _products[productId];
    if (sync == null) {
      return;
    }
    while (!_dropped(epoch, emit) && sync.desired != sync.confirmed) {
      sync.inFlight = true;
      sync.generation++;
      final generation = sync.generation;
      final sent = sync.desired;
      final result = await _setWishlistItem(
        productId: productId,
        isWishlisted: sent,
      );
      if (_dropped(epoch, emit)) {
        return;
      }
      if (generation != sync.generation) {
        return;
      }
      sync.inFlight = false;
      switch (result) {
        case Ok():
          // The write persisted, even if a newer desired value arrived.
          sync.confirmed = sent;
          _acceptConfirmedOrder(productId, sent);
          if (sync.desired != sync.confirmed) {
            _emitReady(emit);
            continue;
          }
        case Err(:final failure):
          if (sync.desired != sent) {
            _emitReady(emit);
            continue;
          }
          sync.desired = sync.confirmed;
          _restoreProduct(productId);
          _mutationFailure = failure;
          _mutationErrorId++;
          _emitReady(emit);
          return;
      }
    }
    _emitReady(emit);
  }

  Future<void> _fetchAddedListing(
    String productId,
    int epoch,
    Emitter<WishlistState> emit,
  ) async {
    final result = await _getListingsByIds([productId]);
    if (_dropped(epoch, emit) || state is! WishlistReady) {
      return;
    }
    if (!(_products[productId]?.desired ?? false)) {
      return;
    }
    if (result case Ok(:final value)) {
      _rememberListings(value);
      _rebuildDisplayed();
      _emitReady(emit);
    }
  }

  void _acceptIds(List<String> ids) {
    _products.clear();
    _orderedIds
      ..clear()
      ..addAll(ids);
    _confirmedOrderedIds
      ..clear()
      ..addAll(ids);
    _displayedProducts.clear();
    _listings.clear();
    _listStatus = WishlistListStatus.idle;
    _listFailure = null;
    _mutationFailure = null;
    for (final id in ids) {
      _products[id] = _ProductSync(confirmed: true);
    }
  }

  void _acceptReloadedIds(List<String> ids) {
    final fetched = ids.toSet();
    for (final id in ids) {
      final sync = _products.putIfAbsent(
        id,
        () => _ProductSync(confirmed: true),
      );
      if (!sync.inFlight) {
        sync.confirmed = true;
        sync.desired = true;
      }
    }
    for (final entry in _products.entries) {
      if (fetched.contains(entry.key) || entry.value.inFlight) {
        continue;
      }
      entry.value.confirmed = false;
      entry.value.desired = false;
    }
    _confirmedOrderedIds
      ..clear()
      ..addAll(ids);
    _rebuildOrderedFromDesired();
  }

  void _rebuildOrderedFromDesired() {
    final next = <String>[];
    for (final id in _orderedIds) {
      if (_products[id]?.desired ?? false) {
        next.add(id);
      }
    }
    for (final id in _confirmedOrderedIds) {
      if ((_products[id]?.desired ?? false) && !next.contains(id)) {
        next.add(id);
      }
    }
    _orderedIds
      ..clear()
      ..addAll(next);
  }

  void _foldHeldSets() {
    final held = List<WishlistSetRequested>.of(_heldSets);
    _heldSets.clear();
    for (final event in held) {
      final sync = _products.putIfAbsent(
        event.productId,
        () => _ProductSync(confirmed: false),
      );
      sync.desired = event.isWishlisted;
      _applyOptimistic(event.productId, event.isWishlisted);
    }
  }

  void _applyOptimistic(String productId, bool isWishlisted) {
    _orderedIds.remove(productId);
    if (isWishlisted) {
      _orderedIds.insert(0, productId);
      if (_listShowsProducts) {
        _rebuildDisplayed();
      }
    } else {
      _displayedProducts.removeWhere((listing) => listing.id == productId);
    }
  }

  void _acceptConfirmedOrder(String productId, bool isWishlisted) {
    _confirmedOrderedIds.remove(productId);
    if (isWishlisted) {
      _confirmedOrderedIds.insert(0, productId);
    }
  }

  void _restoreProduct(String productId) {
    _rebuildOrderedFromDesired();
    if (_products[productId]?.confirmed ?? false) {
      _orderedIds.remove(productId);
      final confirmedIndex = _confirmedOrderedIds.indexOf(productId);
      var insertAt = _orderedIds.length;
      if (confirmedIndex >= 0) {
        insertAt = 0;
        for (var i = 0; i < confirmedIndex; i++) {
          final id = _confirmedOrderedIds[i];
          if (_orderedIds.contains(id)) {
            insertAt++;
          }
        }
      }
      _orderedIds.insert(insertAt.clamp(0, _orderedIds.length), productId);
    }
    _rebuildDisplayed();
  }

  void _rememberListings(List<ProductListing> listings) {
    for (final listing in listings) {
      _listings[listing.id] = listing;
    }
  }

  void _rebuildDisplayed() {
    if (!_listShowsProducts) {
      if (_listStatus == WishlistListStatus.idle) {
        _displayedProducts.clear();
      }
      return;
    }
    _displayedProducts
      ..clear()
      ..addAll([
        for (final id in _orderedIds)
          if (_listings[id] != null) _listings[id]!,
      ]);
  }

  bool get _listShowsProducts =>
      _listStatus == WishlistListStatus.ready ||
      _listStatus == WishlistListStatus.loading ||
      _listStatus == WishlistListStatus.failure;

  void _emitReady(Emitter<WishlistState> emit) {
    if (isClosed || emit.isDone) {
      return;
    }
    emit(
      WishlistReady(
        wishlistedIds: {
          for (final entry in _products.entries)
            if (entry.value.desired) entry.key,
        },
        orderedIds: List<String>.unmodifiable(_orderedIds),
        displayedProducts: List<ProductListing>.unmodifiable(
          _displayedProducts,
        ),
        listStatus: _listStatus,
        listFailure: _listFailure,
        mutationFailure: _mutationFailure,
        mutationErrorId: _mutationErrorId,
      ),
    );
  }

  void _clearSession() {
    _products.clear();
    _orderedIds.clear();
    _confirmedOrderedIds.clear();
    _listings.clear();
    _displayedProducts.clear();
    _heldSets.clear();
    _listStatus = WishlistListStatus.idle;
    _listFailure = null;
    _mutationFailure = null;
    _mutationErrorId = 0;
    _loadErrorId = 0;
    _loadInFlight = false;
    _pendingList = false;
  }

  bool _dropped(int epoch, Emitter<WishlistState> emit) {
    return epoch != _epoch || isClosed || emit.isDone;
  }

  bool _listDropped(int epoch, int generation, Emitter<WishlistState> emit) {
    return _dropped(epoch, emit) || generation != _listGeneration;
  }
}

final class _ProductSync {
  _ProductSync({required this.confirmed}) : desired = confirmed;

  bool desired;
  bool confirmed;
  bool inFlight = false;
  int generation = 0;
}
