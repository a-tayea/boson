import 'dart:math';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/cart/domain/displayed_cart.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/entities/cart_line_seed.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';
import 'package:boson/features/cart/domain/next_quantity_after_add.dart';
import 'package:boson/features/cart/domain/use_cases/cart_use_cases.dart';
import 'package:boson/features/cart/presentation/bloc/cart_event.dart';
import 'package:boson/features/cart/presentation/bloc/cart_state.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Guest or signed-in cart.
///
/// Signed-in writes use one in-flight RPC. Guest writes update memory before
/// the first await and persist through the single guest writer. Auth entry
/// takes its single-flight guard and `isSyncing` before any await.
///
/// An add that arrives before the first successful load is kept and applied
/// to that snapshot. A set or a remove before that snapshot is ignored.
final class CartBloc extends Bloc<CartEvent, CartState> {
  /// Starts at [CartInitial]. Auth dispatches [CartAuthChanged].
  CartBloc({
    required GetCart getCart,
    required SetCartQuantity setCartQuantity,
    required RemoveCartItem removeCartItem,
    required ReadGuestCart readGuestCart,
    required WriteGuestCart writeGuestCart,
    required ClearGuestCart clearGuestCart,
    required FlushGuestWrites flushGuestWrites,
    required MergeGuestCart mergeGuestCart,
    required GetVariantsByIds getVariantsByIds,
  }) : super(const CartInitial()) {
    _getCart = getCart;
    _setCartQuantity = setCartQuantity;
    _removeCartItem = removeCartItem;
    _readGuestCart = readGuestCart;
    _writeGuestCart = writeGuestCart;
    _clearGuestCart = clearGuestCart;
    _flushGuestWrites = flushGuestWrites;
    _mergeGuestCart = mergeGuestCart;
    _getVariantsByIds = getVariantsByIds;
    on<CartLoadRequested>(_onLoad);
    on<CartAuthChanged>(_onAuthChanged);
    on<CartRetryRequested>(_onRetry);
    on<CartAddRequested>(_onAdd);
    on<CartQuantitySetRequested>(_onSet);
    on<CartRemoveRequested>(_onRemove);
    on<CartResetRequested>(_onReset);
  }

  late final GetCart _getCart;
  late final SetCartQuantity _setCartQuantity;
  late final RemoveCartItem _removeCartItem;
  late final ReadGuestCart _readGuestCart;
  late final WriteGuestCart _writeGuestCart;
  late final ClearGuestCart _clearGuestCart;
  late final FlushGuestWrites _flushGuestWrites;
  late final MergeGuestCart _mergeGuestCart;
  late final GetVariantsByIds _getVariantsByIds;

  /// Bumped on reset, a new signed-in load, and a new auth entry.
  var _epoch = 0;

  _CartSource _source = _CartSource.unknown;

  List<CartLine> _confirmed = const [];
  final List<QueuedCartAction> _pending = [];
  QueuedCartAction? _inFlight;
  final List<CartAddRequested> _signedInHeldAdds = [];
  final List<_HeldGuestAdd> _heldAdds = [];

  /// Absolute guest snapshot for the current held-add persist attempt.
  ///
  /// Retry writes this list again. A later owner must not increment the
  /// held quantities onto a snapshot that already includes them.
  List<GuestCartItem>? _intendedGuestSnapshot;

  Failure? _bannerFailure;
  Failure? _storedMutationFailure;

  var _awaitingReconciliation = false;
  var _reconciliationInFlight = false;
  var _workerActive = false;
  var _workerKick = false;
  var _authEntryInFlight = false;
  var _authEntryBlockedOnPersist = false;
  var _isSyncing = false;
  var _persistFailed = false;
  var _mergeFailed = false;
  var _localClearFailed = false;
  var _itemsWereAdjusted = false;
  var _guestLoadFailed = false;
  var _needsLocalClear = false;
  var _guestLineCapReached = false;

  Future<void> _onLoad(CartLoadRequested event, Emitter<CartState> emit) async {
    if (state is CartLoading) {
      return;
    }
    // Checkout reloads the cart after place. That load must not abort an
    // in-flight merge, a persist-blocked auth entry, or a failed merge.
    if (_authEntryInFlight ||
        _isSyncing ||
        _mergeFailed ||
        _authEntryBlockedOnPersist) {
      return;
    }
    _epoch++;
    final epoch = _epoch;
    _authEntryInFlight = false;
    _authEntryBlockedOnPersist = false;
    _isSyncing = false;
    _source = _CartSource.authenticated;
    _guestLineCapReached = false;
    _clearAuthenticatedSession(clearGuestHolds: false);
    emit(const CartLoading());
    final result = await _getCart();
    if (_dropped(epoch, emit)) {
      return;
    }
    switch (result) {
      case Ok(:final value):
        _persistFailed = false;
        if (!_mergeFailed && !_localClearFailed) {
          _bannerFailure = null;
        }
        _acceptSnapshot(value);
        _foldSignedInHeldAdds();
        _emitReady(emit, epoch);
        await _drain(emit);
      case Err(:final failure):
        emit(CartLoadFailure(failure));
    }
  }

  Future<void> _onAuthChanged(
    CartAuthChanged event,
    Emitter<CartState> emit,
  ) async {
    if (event.isAuthenticated) {
      await _beginAuthEntry(emit);
      return;
    }
    // PasswordRecovery and EmailConfirmationPending are guest outcomes.
    // An idle ready cart stays as it is. An auth entry still in flight
    // is a different session and must not finish merge, get_cart, or clear.
    if (_authEntryInFlight || _isSyncing) {
      await _cancelAuthEntryForGuest(emit);
      return;
    }
    if (_isReadyGuest || _isReadyAuthenticated) {
      return;
    }
    if (state is! CartInitial && !_guestLoadFailed) {
      return;
    }
    _epoch++;
    final epoch = _epoch;
    _source = _CartSource.guest;
    await _loadGuest(emit, epoch);
  }

  Future<void> _onRetry(
    CartRetryRequested event,
    Emitter<CartState> emit,
  ) async {
    if (_localClearFailed) {
      await _retryLocalClear(emit, _epoch);
      return;
    }
    if (_mergeFailed) {
      _mergeFailed = false;
      await _beginAuthEntry(emit);
      return;
    }
    if (_persistFailed && _authEntryBlockedOnPersist) {
      final epoch = _epoch;
      final rewritten = await _rewriteBlockedGuestSnapshot(emit, epoch);
      if (_dropped(epoch, emit) || !rewritten) {
        return;
      }
      await _continueAuthEntry(emit, epoch);
      return;
    }
    if (_needsLocalClear) {
      await _retryGuestClear(emit, _epoch);
      return;
    }
    if (_persistFailed && _source == _CartSource.guest) {
      await _retryGuestPersist(emit, _epoch);
      return;
    }
    if (state is CartLoadFailure) {
      if (_source == _CartSource.guest || _guestLoadFailed) {
        _epoch++;
        final epoch = _epoch;
        _source = _CartSource.guest;
        await _loadGuest(emit, epoch);
        return;
      }
      await _retryLoad(emit);
      return;
    }
    if (state is CartReady && _awaitingReconciliation) {
      await _retryReconciliation(emit);
    }
  }

  Future<void> _retryLoad(Emitter<CartState> emit) async {
    final epoch = _epoch;
    emit(const CartLoading());
    final result = await _getCart();
    if (_dropped(epoch, emit)) {
      return;
    }
    switch (result) {
      case Ok(:final value):
        _acceptSnapshot(value);
        _foldSignedInHeldAdds();
        _emitReady(emit, epoch);
        await _drain(emit);
      case Err(:final failure):
        emit(CartLoadFailure(failure));
    }
  }

  Future<void> _retryReconciliation(Emitter<CartState> emit) async {
    if (_reconciliationInFlight) {
      _epoch++;
    }
    final epoch = _epoch;
    _reconciliationInFlight = true;
    final result = await _getCart();
    if (_dropped(epoch, emit)) {
      return;
    }
    _reconciliationInFlight = false;
    switch (result) {
      case Ok(:final value):
        _acceptSnapshot(value);
        _awaitingReconciliation = false;
        _bannerFailure = _storedMutationFailure;
        _emitReady(emit, epoch);
        await _drain(emit);
      case Err(:final failure):
        _awaitingReconciliation = true;
        _bannerFailure = failure;
        _emitReady(emit, epoch);
    }
  }

  Future<void> _onAdd(CartAddRequested event, Emitter<CartState> emit) async {
    final epoch = _epoch;
    if (_blocksMutation) {
      return;
    }
    if (_usesGuestMutations) {
      if (state is! CartReady) {
        _heldAdds.add(_HeldGuestAdd(event, epoch));
        return;
      }
      final changed = _applyGuestAdd(event);
      if (changed) {
        _clearGuestLineCap();
      }
      _emitReady(emit, epoch);
      if (!changed) {
        return;
      }
      await _persistGuestMemory(emit, epoch);
      return;
    }
    if (_awaitingReconciliation) {
      return;
    }
    if (state is! CartReady) {
      _signedInHeldAdds.add(event);
      return;
    }
    if (!_enqueueAdd(event)) {
      return;
    }
    _emitReady(emit, epoch);
    await _drain(emit);
  }

  Future<void> _onSet(
    CartQuantitySetRequested event,
    Emitter<CartState> emit,
  ) async {
    final epoch = _epoch;
    if (_blocksMutation) {
      return;
    }
    if (_usesGuestMutations) {
      if (state is! CartReady) {
        return;
      }
      if (!_applyGuestSet(event)) {
        return;
      }
      _clearGuestLineCap();
      _emitReady(emit, epoch);
      await _persistGuestMemory(emit, epoch);
      return;
    }
    if (state is! CartReady || _awaitingReconciliation) {
      return;
    }
    final displayed = _displayedLine(event.variantId);
    if (displayed == null || displayed.quantity == event.quantity) {
      return;
    }
    _replacePending(
      enqueueCartAction(
        pending: _pending,
        inFlight: _inFlight,
        variantInConfirmed: _variantInConfirmed(event.variantId),
        action: QueuedSet(variantId: event.variantId, quantity: event.quantity),
      ),
    );
    _emitReady(emit, epoch);
    await _drain(emit);
  }

  Future<void> _onRemove(
    CartRemoveRequested event,
    Emitter<CartState> emit,
  ) async {
    final epoch = _epoch;
    if (_blocksMutation) {
      return;
    }
    if (_usesGuestMutations) {
      if (state is! CartReady) {
        return;
      }
      if (!_applyGuestRemove(event.variantId)) {
        return;
      }
      _clearGuestLineCap();
      _emitReady(emit, epoch);
      await _persistGuestMemory(emit, epoch);
      return;
    }
    if (state is! CartReady || _awaitingReconciliation) {
      return;
    }
    if (_displayedLine(event.variantId) == null) {
      return;
    }
    _replacePending(
      enqueueCartAction(
        pending: _pending,
        inFlight: _inFlight,
        variantInConfirmed: _variantInConfirmed(event.variantId),
        action: QueuedRemove(event.variantId),
      ),
    );
    _emitReady(emit, epoch);
    await _drain(emit);
  }

  Future<void> _onReset(
    CartResetRequested event,
    Emitter<CartState> emit,
  ) async {
    _epoch++;
    final epoch = _epoch;
    _authEntryInFlight = false;
    _authEntryBlockedOnPersist = false;
    _isSyncing = false;
    _mergeFailed = false;
    final needsClear = _localClearFailed || _needsLocalClear;
    _localClearFailed = false;
    _guestLineCapReached = false;
    _clearAuthenticatedSession(clearGuestHolds: false);
    _source = _CartSource.guest;
    emit(const CartLoading());

    if (needsClear) {
      // Freeze guest mutations before the await so a later clear Retry
      // cannot delete items added while the leftover snapshot is showing.
      _needsLocalClear = true;
      final cleared = await _clearGuestCart();
      if (_dropped(epoch, emit)) {
        return;
      }
      switch (cleared) {
        case Ok():
          _needsLocalClear = false;
          _heldAdds.clear();
          _intendedGuestSnapshot = null;
        case Err(:final failure):
          _needsLocalClear = true;
          _persistFailed = true;
          _bannerFailure = failure;
      }
    }

    if (!_needsLocalClear) {
      final persisted = await _settleHeldAdds(emit, epoch);
      if (_dropped(epoch, emit)) {
        return;
      }
      if (!persisted) {
        await _loadGuest(emit, epoch, keepPersistFailure: true);
        return;
      }
    }

    await _loadGuest(emit, epoch, keepPersistFailure: _needsLocalClear);
  }

  Future<void> _beginAuthEntry(Emitter<CartState> emit) async {
    if (_authEntryInFlight) {
      return;
    }
    _authEntryInFlight = true;
    _isSyncing = true;
    _mergeFailed = false;
    _authEntryBlockedOnPersist = false;
    if (state is CartReady) {
      _emitReady(emit, _epoch);
    } else if (state is! CartLoading) {
      emit(const CartLoading());
    }
    _epoch++;
    final epoch = _epoch;
    await _continueAuthEntry(emit, epoch);
  }

  Future<void> _continueAuthEntry(Emitter<CartState> emit, int epoch) async {
    final held = await _settleHeldAdds(emit, epoch);
    if (_dropped(epoch, emit)) {
      return;
    }
    if (!held) {
      _authEntryBlockedOnPersist = true;
      _isSyncing = true;
      await _showGuestAfterBlockedEntry(emit, epoch);
      return;
    }

    final flush = await _flushGuestWrites();
    if (_dropped(epoch, emit)) {
      return;
    }
    if (flush case Err(:final failure)) {
      _persistFailed = true;
      _bannerFailure = failure;
      _authEntryBlockedOnPersist = true;
      _isSyncing = true;
      await _showGuestAfterBlockedEntry(emit, epoch);
      return;
    }

    final read = await _readGuestCart();
    if (_dropped(epoch, emit)) {
      return;
    }
    if (read case Err(:final failure)) {
      _persistFailed = true;
      _bannerFailure = failure;
      _authEntryBlockedOnPersist = true;
      _isSyncing = true;
      await _showGuestAfterBlockedEntry(emit, epoch);
      return;
    }

    final items = (read as Ok<List<GuestCartItem>>).value;
    if (items.isEmpty) {
      _source = _CartSource.authenticated;
      final loaded = await _getCart();
      if (_dropped(epoch, emit)) {
        return;
      }
      await _finishRemoteLoad(emit, epoch, loaded);
      _releaseAuthEntry(epoch);
      return;
    }

    final merged = await _mergeGuestCart(items);
    if (_dropped(epoch, emit)) {
      return;
    }
    switch (merged) {
      case Err(:final failure):
        _mergeFailed = true;
        _isSyncing = false;
        _persistFailed = false;
        _bannerFailure = failure;
        _source = _CartSource.guest;
        _releaseAuthEntry(epoch);
        if (_confirmed.isEmpty) {
          await _hydrateGuestLines(emit, epoch, items);
          return;
        }
        _emitReady(emit, epoch);
      case Ok(:final value):
        final cleared = await _clearGuestCart();
        if (_dropped(epoch, emit)) {
          return;
        }
        _acceptSnapshot(value.cart);
        _itemsWereAdjusted =
            value.adjusted.isNotEmpty || value.removed.isNotEmpty;
        _source = _CartSource.authenticated;
        _persistFailed = false;
        _mergeFailed = false;
        _guestLineCapReached = false;
        _needsLocalClear = false;
        _bannerFailure = null;
        _isSyncing = false;
        switch (cleared) {
          case Err(:final failure):
            _localClearFailed = true;
            _bannerFailure = failure;
          case Ok():
            _localClearFailed = false;
        }
        _emitReady(emit, epoch);
        _releaseAuthEntry(epoch);
    }
  }

  /// Signed-out auth arrived while merge, clear, or `get_cart` was running.
  ///
  /// The epoch bump makes that flight return before it clears storage or
  /// emits. This session reloads the guest snapshot instead.
  Future<void> _cancelAuthEntryForGuest(Emitter<CartState> emit) async {
    _epoch++;
    final epoch = _epoch;
    _authEntryInFlight = false;
    _authEntryBlockedOnPersist = false;
    _isSyncing = false;
    _mergeFailed = false;
    _guestLineCapReached = false;
    _source = _CartSource.guest;
    if (state is! CartLoading) {
      emit(const CartLoading());
    }
    final persisted = await _settleHeldAdds(emit, epoch);
    if (_dropped(epoch, emit)) {
      return;
    }
    await _loadGuest(emit, epoch, keepPersistFailure: !persisted);
  }

  Future<void> _loadGuest(
    Emitter<CartState> emit,
    int epoch, {
    bool keepPersistFailure = false,
  }) async {
    _guestLoadFailed = false;
    _guestLineCapReached = false;
    _source = _CartSource.guest;
    if (state is! CartLoading) {
      emit(const CartLoading());
    }
    final flush = await _flushGuestWrites();
    if (_dropped(epoch, emit)) {
      return;
    }
    final flushFailed = flush is Err;
    final read = await _readGuestCart();
    if (_dropped(epoch, emit)) {
      return;
    }
    if (read case Err(:final failure)) {
      _guestLoadFailed = true;
      emit(CartLoadFailure(failure));
      return;
    }
    final stored = (read as Ok<List<GuestCartItem>>).value;
    final showIntended = keepPersistFailure && _intendedGuestSnapshot != null;
    await _hydrateGuestLines(
      emit,
      epoch,
      showIntended ? _intendedGuestSnapshot! : stored,
      publish: false,
    );
    if (_dropped(epoch, emit) || state is CartLoadFailure) {
      return;
    }
    if (flush case Err(:final failure) when flushFailed) {
      _persistFailed = true;
      _bannerFailure = failure;
    } else if (!keepPersistFailure) {
      _persistFailed = false;
    }
    if (_needsLocalClear ||
        (_persistFailed && _intendedGuestSnapshot != null)) {
      _emitReady(emit, epoch);
      return;
    }
    await _foldGuestHeldAdds(emit, epoch);
    if (_dropped(epoch, emit)) {
      return;
    }
    _emitReady(emit, epoch);
  }

  Future<void> _hydrateGuestLines(
    Emitter<CartState> emit,
    int epoch,
    List<GuestCartItem> stored, {
    bool publish = true,
  }) async {
    if (stored.isEmpty) {
      _confirmed = const [];
      if (publish) {
        _emitReady(emit, epoch);
      }
      return;
    }
    final listings = await _getVariantsByIds([
      for (final item in stored) item.variantId,
    ]);
    if (_dropped(epoch, emit)) {
      return;
    }
    switch (listings) {
      case Err(:final failure):
        _guestLoadFailed = true;
        emit(CartLoadFailure(failure));
      case Ok(:final value):
        final byId = {for (final listing in value) listing.id: listing};
        final kept = <GuestCartItem>[];
        final lines = <CartLine>[];
        for (final item in stored) {
          final listing = byId[item.variantId];
          if (listing == null) {
            continue;
          }
          kept.add(item);
          lines.add(_guestLine(listing, item.qty));
        }
        _confirmed = lines;
        if (kept.length != stored.length) {
          final written = await _writeGuestCart(kept);
          if (_dropped(epoch, emit)) {
            return;
          }
          if (written case Err(:final failure)) {
            _persistFailed = true;
            _bannerFailure = failure;
          }
        }
        if (publish) {
          _emitReady(emit, epoch);
        }
    }
  }

  Future<void> _foldGuestHeldAdds(Emitter<CartState> emit, int epoch) async {
    if (_heldAdds.isEmpty) {
      return;
    }
    var changed = false;
    for (final held in List<_HeldGuestAdd>.of(_heldAdds)) {
      if (_applyGuestAdd(held.event)) {
        changed = true;
      }
    }
    if (!changed) {
      if (epoch == _epoch) {
        _heldAdds.clear();
      }
      return;
    }
    if (epoch != _epoch) {
      return;
    }
    final intended = List<GuestCartItem>.unmodifiable(_memoryGuestItems());
    _intendedGuestSnapshot = intended;
    _emitReady(emit, epoch);
    final written = await _writeGuestCart(intended);
    if (_dropped(epoch, emit)) {
      return;
    }
    if (written case Err(:final failure)) {
      _persistFailed = true;
      _bannerFailure = failure;
      _emitReady(emit, epoch);
      return;
    }
    _heldAdds.clear();
    _intendedGuestSnapshot = null;
    _persistFailed = false;
    if (_bannerFailure is! ValidationFailure) {
      _bannerFailure = null;
    }
    _emitReady(emit, epoch);
  }

  /// Writes the held-add ledger once.
  ///
  /// A stale caller must not clear the ledger. [ownerEpoch] is the epoch
  /// that claimed the adds.
  Future<bool> _settleHeldAdds(Emitter<CartState> emit, int ownerEpoch) async {
    if (_heldAdds.isEmpty && _intendedGuestSnapshot == null) {
      return true;
    }

    final flush = await _flushGuestWrites();
    if (_dropped(ownerEpoch, emit)) {
      return false;
    }
    final read = await _readGuestCart();
    if (_dropped(ownerEpoch, emit)) {
      return false;
    }
    if (read case Err(:final failure)) {
      if (ownerEpoch == _epoch) {
        _persistFailed = true;
        _bannerFailure = failure;
      }
      return false;
    }

    final stored = (read as Ok<List<GuestCartItem>>).value;
    final intended = _intendedGuestSnapshot;
    final flushFailed = flush is Err<void>;
    // A failed flush means the writer still has an error. Matching storage
    // is not enough: only a later successful write clears that error.
    if (intended != null && _sameGuestItems(stored, intended) && !flushFailed) {
      if (ownerEpoch == _epoch) {
        _heldAdds.clear();
        _intendedGuestSnapshot = null;
        _persistFailed = false;
      }
      return true;
    }

    final snapshot = intended ?? _applyHeldAddsToItems(stored);
    if (ownerEpoch != _epoch) {
      return false;
    }
    _intendedGuestSnapshot = snapshot;
    final written = await _writeGuestCart(snapshot);
    if (_dropped(ownerEpoch, emit)) {
      return false;
    }
    if (written case Err(:final failure)) {
      _persistFailed = true;
      _bannerFailure = failure;
      return false;
    }
    _heldAdds.clear();
    _intendedGuestSnapshot = null;
    _persistFailed = false;
    return true;
  }

  Future<void> _persistGuestMemory(Emitter<CartState> emit, int epoch) async {
    final items = List<GuestCartItem>.unmodifiable(_memoryGuestItems());
    if (_heldAdds.isNotEmpty || _intendedGuestSnapshot != null) {
      _intendedGuestSnapshot = items;
    }
    final written = await _writeGuestCart(items);
    if (_dropped(epoch, emit)) {
      return;
    }
    if (written case Err(:final failure)) {
      _persistFailed = true;
      _bannerFailure = failure;
      _emitReady(emit, epoch);
      return;
    }
    _heldAdds.clear();
    _intendedGuestSnapshot = null;
    _persistFailed = false;
    if (_bannerFailure is! ValidationFailure) {
      _bannerFailure = null;
    }
    _emitReady(emit, epoch);
  }

  /// Rewrites the snapshot that blocked auth entry, then lets the caller
  /// flush and merge. An empty in-flight load has nothing safe to write.
  Future<bool> _rewriteBlockedGuestSnapshot(
    Emitter<CartState> emit,
    int epoch,
  ) async {
    final authoritative =
        _intendedGuestSnapshot != null ||
        _heldAdds.isNotEmpty ||
        state is CartReady;
    if (!authoritative) {
      return true;
    }
    final items = List<GuestCartItem>.unmodifiable(
      _intendedGuestSnapshot ?? _memoryGuestItems(),
    );
    final written = await _writeGuestCart(items);
    if (_dropped(epoch, emit)) {
      return false;
    }
    if (written case Err(:final failure)) {
      _persistFailed = true;
      _bannerFailure = failure;
      _authEntryBlockedOnPersist = true;
      _isSyncing = true;
      _emitReady(emit, epoch);
      return false;
    }
    _heldAdds.clear();
    _intendedGuestSnapshot = null;
    _persistFailed = false;
    return true;
  }

  Future<void> _retryGuestPersist(Emitter<CartState> emit, int epoch) async {
    final intended = _intendedGuestSnapshot;
    if (intended != null) {
      final written = await _writeGuestCart(intended);
      if (_dropped(epoch, emit)) {
        return;
      }
      if (written case Err(:final failure)) {
        _persistFailed = true;
        _bannerFailure = failure;
        _emitReady(emit, epoch);
        return;
      }
      _heldAdds.clear();
      _intendedGuestSnapshot = null;
      _persistFailed = false;
      _bannerFailure = null;
      await _loadGuest(emit, epoch);
      return;
    }
    await _persistGuestMemory(emit, epoch);
  }

  Future<void> _retryLocalClear(Emitter<CartState> emit, int epoch) async {
    final cleared = await _clearGuestCart();
    if (_dropped(epoch, emit)) {
      return;
    }
    if (cleared case Err(:final failure)) {
      _localClearFailed = true;
      _bannerFailure = failure;
      _emitReady(emit, epoch);
      return;
    }
    _localClearFailed = false;
    _bannerFailure = null;
    _emitReady(emit, epoch);
  }

  Future<void> _retryGuestClear(Emitter<CartState> emit, int epoch) async {
    final cleared = await _clearGuestCart();
    if (_dropped(epoch, emit)) {
      return;
    }
    if (cleared case Err(:final failure)) {
      _persistFailed = true;
      _needsLocalClear = true;
      _bannerFailure = failure;
      _emitReady(emit, epoch);
      return;
    }
    _needsLocalClear = false;
    _persistFailed = false;
    _guestLineCapReached = false;
    _heldAdds.clear();
    _intendedGuestSnapshot = null;
    _confirmed = const [];
    _bannerFailure = null;
    _emitReady(emit, epoch);
  }

  Future<void> _showGuestAfterBlockedEntry(
    Emitter<CartState> emit,
    int epoch,
  ) async {
    _source = _CartSource.guest;
    _isSyncing = true;
    if (_confirmed.isNotEmpty || state is CartReady) {
      _emitReady(emit, epoch);
      return;
    }
    final read = await _readGuestCart();
    if (_dropped(epoch, emit)) {
      return;
    }
    if (read is Ok<List<GuestCartItem>>) {
      await _hydrateGuestLines(emit, epoch, read.value);
      if (_dropped(epoch, emit) || state is CartLoadFailure) {
        return;
      }
      _isSyncing = true;
      _emitReady(emit, epoch);
      return;
    }
    emit(const CartLoading());
  }

  Future<void> _finishRemoteLoad(
    Emitter<CartState> emit,
    int epoch,
    Result<List<CartLine>> loaded,
  ) async {
    _isSyncing = false;
    switch (loaded) {
      case Ok(:final value):
        _acceptSnapshot(value);
        _persistFailed = false;
        _needsLocalClear = false;
        _guestLineCapReached = false;
        _bannerFailure = null;
        _emitReady(emit, epoch);
        await _drain(emit);
      case Err(:final failure):
        emit(CartLoadFailure(failure));
    }
  }

  void _releaseAuthEntry(int epoch) {
    if (epoch == _epoch) {
      _authEntryInFlight = false;
      _isSyncing = false;
    }
  }

  bool _applyGuestAdd(CartAddRequested event) {
    final current = _guestQuantity(event.variantId);
    final stock = current == 0
        ? event.seed.stock
        : _guestStock(event.variantId, event.seed.stock);
    final next = min(cartQuantityCap, min(stock, current + event.quantity));
    if (next <= current) {
      return false;
    }
    if (current == 0 && _confirmed.length >= guestCartDistinctLineCap) {
      _guestLineCapReached = true;
      _bannerFailure = const ValidationFailure();
      return false;
    }
    _upsertGuestLine(event.variantId, next, event.seed);
    return true;
  }

  bool _applyGuestSet(CartQuantitySetRequested event) {
    final line = _guestLineById(event.variantId);
    if (line == null || event.quantity < 1) {
      return false;
    }
    final next = min(cartQuantityCap, min(line.stock, event.quantity));
    if (next == line.quantity || next < 1) {
      return false;
    }
    _upsertGuestLine(
      event.variantId,
      next,
      CartLineSeed(
        productId: line.productId,
        unitPricePiasters: line.unitPricePiasters,
        name: line.name,
        color: line.color,
        storageOrSize: line.storageOrSize,
        thumbnailPath: line.thumbnailPath,
        stock: line.stock,
      ),
    );
    return true;
  }

  bool _applyGuestRemove(String variantId) {
    if (_guestLineById(variantId) == null) {
      return false;
    }
    _confirmed = [
      for (final line in _confirmed)
        if (line.variantId != variantId) line,
    ];
    return true;
  }

  List<GuestCartItem> _applyHeldAddsToItems(List<GuestCartItem> stored) {
    final items = [...stored];
    for (final held in _heldAdds) {
      final index = items.indexWhere(
        (item) => item.variantId == held.event.variantId,
      );
      final current = index < 0 ? 0 : items[index].qty;
      final stock = held.event.seed.stock;
      final next = min(
        cartQuantityCap,
        min(stock, current + held.event.quantity),
      );
      if (next <= current) {
        continue;
      }
      if (index < 0 && items.length >= guestCartDistinctLineCap) {
        continue;
      }
      final item = GuestCartItem(variantId: held.event.variantId, qty: next);
      if (index < 0) {
        items.add(item);
      } else {
        items[index] = item;
      }
    }
    return List<GuestCartItem>.unmodifiable(items);
  }

  void _upsertGuestLine(String variantId, int quantity, CartLineSeed seed) {
    final existing = _guestLineById(variantId);
    final stock = existing?.stock ?? seed.stock;
    final line = CartLine(
      id: '',
      createdAt: existing?.createdAt ?? DateTime.utc(0),
      variantId: variantId,
      productId: existing?.productId ?? seed.productId,
      quantity: quantity,
      unitPricePiasters: existing?.unitPricePiasters ?? seed.unitPricePiasters,
      name: existing?.name ?? seed.name,
      color: existing?.color ?? seed.color,
      storageOrSize: existing?.storageOrSize ?? seed.storageOrSize,
      thumbnailPath: existing?.thumbnailPath ?? seed.thumbnailPath,
      stock: stock,
      isAvailable: true,
      isShort: stock < quantity,
    );
    if (existing == null) {
      _confirmed = [..._confirmed, line];
      return;
    }
    _confirmed = [
      for (final item in _confirmed)
        if (item.variantId == variantId) line else item,
    ];
  }

  CartLine _guestLine(ProductVariantListing listing, int quantity) {
    return CartLine(
      id: '',
      createdAt: DateTime.utc(0),
      variantId: listing.id,
      productId: listing.productId,
      quantity: quantity,
      unitPricePiasters: listing.pricePiasters,
      name: listing.productName,
      color: listing.color,
      storageOrSize: listing.storageOrSize,
      thumbnailPath: listing.thumbnailPath,
      stock: listing.stock,
      isAvailable: true,
      isShort: listing.stock < quantity,
    );
  }

  List<GuestCartItem> _memoryGuestItems() {
    return [
      for (final line in _confirmed)
        GuestCartItem(variantId: line.variantId, qty: line.quantity),
    ];
  }

  int _guestQuantity(String variantId) {
    return _guestLineById(variantId)?.quantity ?? 0;
  }

  int _guestStock(String variantId, int fallback) {
    return _guestLineById(variantId)?.stock ?? fallback;
  }

  CartLine? _guestLineById(String variantId) {
    for (final line in _confirmed) {
      if (line.variantId == variantId) {
        return line;
      }
    }
    return null;
  }

  bool _sameGuestItems(List<GuestCartItem> left, List<GuestCartItem> right) {
    if (left.length != right.length) {
      return false;
    }
    for (var index = 0; index < left.length; index++) {
      if (left[index] != right[index]) {
        return false;
      }
    }
    return true;
  }

  bool get _blocksMutation =>
      _awaitingReconciliation || _isSyncing || _mergeFailed || _needsLocalClear;

  bool get _usesGuestMutations => _source != _CartSource.authenticated;

  bool get _isReadyGuest => state is CartReady && _source == _CartSource.guest;

  bool get _isReadyAuthenticated =>
      state is CartReady && _source == _CartSource.authenticated;

  void _acceptSnapshot(List<CartLine> lines) {
    _confirmed = List<CartLine>.of(lines);
  }

  void _foldSignedInHeldAdds() {
    final held = List<CartAddRequested>.of(_signedInHeldAdds);
    _signedInHeldAdds.clear();
    for (final add in held) {
      _enqueueAdd(add);
    }
  }

  bool _enqueueAdd(CartAddRequested event) {
    final next = nextQuantityAfterAdd(
      displayedQuantity: _displayedQuantity(event.variantId),
      addQuantity: event.quantity,
    );
    if (next == null) {
      return false;
    }
    _replacePending(
      enqueueCartAction(
        pending: _pending,
        inFlight: _inFlight,
        variantInConfirmed: _variantInConfirmed(event.variantId),
        action: QueuedSet(
          variantId: event.variantId,
          quantity: next,
          seed: event.seed,
        ),
      ),
    );
    return true;
  }

  void _replacePending(List<QueuedCartAction> pending) {
    _pending
      ..clear()
      ..addAll(pending);
  }

  bool _variantInConfirmed(String variantId) {
    return _confirmed.any((line) => line.variantId == variantId);
  }

  int _displayedQuantity(String variantId) {
    return _displayedLine(variantId)?.quantity ?? 0;
  }

  CartLine? _displayedLine(String variantId) {
    for (final line in _projected()) {
      if (line.variantId == variantId) {
        return line;
      }
    }
    return null;
  }

  List<CartLine> _projected() {
    if (_source == _CartSource.guest) {
      return List<CartLine>.of(_confirmed);
    }
    return projectDisplayedCart(
      confirmed: _confirmed,
      actions: [?_inFlight, ..._pending],
    );
  }

  void _emitReady(Emitter<CartState> emit, int epoch) {
    if (_dropped(epoch, emit)) {
      return;
    }
    emit(
      CartReady(
        confirmed: List<CartLine>.unmodifiable(_confirmed),
        displayed: List<CartLine>.unmodifiable(_projected()),
        failure: _bannerFailure,
        awaitingReconciliation: _awaitingReconciliation,
        isGuest: _source == _CartSource.guest,
        isSyncing: _isSyncing,
        persistFailed: _persistFailed,
        mergeFailed: _mergeFailed,
        localClearFailed: _localClearFailed,
        itemsWereAdjusted: _itemsWereAdjusted,
        needsLocalClear: _needsLocalClear,
        guestLineCapReached: _guestLineCapReached,
      ),
    );
  }

  /// Drops a stale 50-line refusal after a later valid guest mutation.
  void _clearGuestLineCap() {
    if (!_guestLineCapReached) {
      return;
    }
    _guestLineCapReached = false;
    if (_bannerFailure is ValidationFailure) {
      _bannerFailure = null;
    }
  }

  void _clearAuthenticatedSession({required bool clearGuestHolds}) {
    _confirmed = const [];
    _pending.clear();
    _inFlight = null;
    _signedInHeldAdds.clear();
    if (clearGuestHolds) {
      _heldAdds.clear();
      _intendedGuestSnapshot = null;
      _persistFailed = false;
      _guestLoadFailed = false;
    }
    _bannerFailure = null;
    _storedMutationFailure = null;
    _awaitingReconciliation = false;
    _reconciliationInFlight = false;
    _itemsWereAdjusted = false;
    _guestLineCapReached = false;
  }

  bool _dropped(int epoch, Emitter<CartState> emit) {
    return epoch != _epoch || isClosed || emit.isDone;
  }

  Future<void> _drain(Emitter<CartState> emit) async {
    if (_workerActive) {
      _workerKick = true;
      return;
    }
    _workerActive = true;
    try {
      while (_pending.isNotEmpty && !_awaitingReconciliation && !isClosed) {
        if (emit.isDone) {
          return;
        }
        final epoch = _epoch;
        final action = _pending.removeAt(0);
        _inFlight = action;
        _emitReady(emit, epoch);
        final result = await _send(action);
        if (_dropped(epoch, emit)) {
          if (identical(_inFlight, action)) {
            _inFlight = null;
          }
          return;
        }
        _inFlight = null;
        switch (result) {
          case Ok(:final value):
            _acceptSnapshot(value);
            _bannerFailure = null;
            _storedMutationFailure = null;
            _emitReady(emit, epoch);
          case Err(:final failure):
            final mutationFailure = failure;
            _storedMutationFailure = mutationFailure;
            _emitReady(emit, epoch);
            final refetch = await _getCart();
            if (_dropped(epoch, emit)) {
              return;
            }
            switch (refetch) {
              case Ok(:final value):
                _acceptSnapshot(value);
                _awaitingReconciliation = false;
                _bannerFailure = mutationFailure;
                _emitReady(emit, epoch);
              case Err(failure: final refreshFailure):
                _awaitingReconciliation = true;
                _bannerFailure = refreshFailure;
                _emitReady(emit, epoch);
                return;
            }
        }
      }
    } finally {
      _workerActive = false;
      final kick = _workerKick;
      _workerKick = false;
      if (kick &&
          !isClosed &&
          !emit.isDone &&
          _pending.isNotEmpty &&
          !_awaitingReconciliation &&
          state is CartReady &&
          _source == _CartSource.authenticated) {
        await _drain(emit);
      }
    }
  }

  Future<Result<List<CartLine>>> _send(QueuedCartAction action) {
    return switch (action) {
      QueuedSet(:final variantId, :final quantity) => _setCartQuantity(
        variantId: variantId,
        quantity: quantity,
      ),
      QueuedRemove(:final variantId) => _removeCartItem(variantId: variantId),
    };
  }
}

enum _CartSource { unknown, guest, authenticated }

final class _HeldGuestAdd {
  _HeldGuestAdd(this.event, this.epoch);

  final CartAddRequested event;
  final int epoch;
}
