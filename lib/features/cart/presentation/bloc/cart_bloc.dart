import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/cart/domain/displayed_cart.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/next_quantity_after_add.dart';
import 'package:boson/features/cart/domain/use_cases/cart_use_cases.dart';
import 'package:boson/features/cart/presentation/bloc/cart_event.dart';
import 'package:boson/features/cart/presentation/bloc/cart_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Authenticated cart, with one mutation in flight.
///
/// Handlers update the displayed cart immediately. The handler that finds
/// the queue idle sends a single RPC. Later handlers only enqueue, because
/// `sequential()` would hold that optimistic update until the RPC returned.
/// The in-flight flag is set before the first await.
///
/// An add that arrives before the first successful load is kept and applied
/// to that snapshot. A set or a remove before that snapshot is ignored.
final class CartBloc extends Bloc<CartEvent, CartState> {
  /// Starts at [CartInitial]. Auth dispatches the load.
  CartBloc({
    required GetCart getCart,
    required SetCartQuantity setCartQuantity,
    required RemoveCartItem removeCartItem,
  }) : super(const CartInitial()) {
    _getCart = getCart;
    _setCartQuantity = setCartQuantity;
    _removeCartItem = removeCartItem;
    on<CartLoadRequested>(_onLoad);
    on<CartRetryRequested>(_onRetry);
    on<CartAddRequested>(_onAdd);
    on<CartQuantitySetRequested>(_onSet);
    on<CartRemoveRequested>(_onRemove);
    on<CartResetRequested>(_onReset);
  }

  late final GetCart _getCart;
  late final SetCartQuantity _setCartQuantity;
  late final RemoveCartItem _removeCartItem;

  /// Bumped on reset and when a newer `get_cart` supersedes one in flight.
  var _epoch = 0;

  List<CartLine> _confirmed = const [];
  final List<QueuedCartAction> _pending = [];
  QueuedCartAction? _inFlight;
  final List<CartAddRequested> _heldAdds = [];

  /// Banner currently on a ready cart.
  Failure? _bannerFailure;

  /// Mutation dropped before a refresh that also failed.
  ///
  /// Shown again after that refresh succeeds.
  Failure? _storedMutationFailure;

  var _awaitingReconciliation = false;
  var _reconciliationInFlight = false;
  var _workerActive = false;
  var _workerKick = false;

  Future<void> _onLoad(CartLoadRequested event, Emitter<CartState> emit) async {
    if (state is CartLoading) {
      return;
    }
    _epoch++;
    final epoch = _epoch;
    _clearSession();
    emit(const CartLoading());
    final result = await _getCart();
    if (_dropped(epoch, emit)) {
      return;
    }
    switch (result) {
      case Ok(:final value):
        _acceptSnapshot(value);
        _foldHeldAdds();
        _emitReady(emit);
        await _drain(emit);
      case Err(:final failure):
        emit(CartLoadFailure(failure));
    }
  }

  Future<void> _onRetry(
    CartRetryRequested event,
    Emitter<CartState> emit,
  ) async {
    if (state is CartLoadFailure) {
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
        _foldHeldAdds();
        _emitReady(emit);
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
        _emitReady(emit);
        await _drain(emit);
      case Err(:final failure):
        _awaitingReconciliation = true;
        _bannerFailure = failure;
        _emitReady(emit);
    }
  }

  Future<void> _onAdd(CartAddRequested event, Emitter<CartState> emit) async {
    if (_awaitingReconciliation) {
      return;
    }
    if (state is! CartReady) {
      _heldAdds.add(event);
      return;
    }
    if (!_enqueueAdd(event)) {
      return;
    }
    _emitReady(emit);
    await _drain(emit);
  }

  Future<void> _onSet(
    CartQuantitySetRequested event,
    Emitter<CartState> emit,
  ) async {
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
    _emitReady(emit);
    await _drain(emit);
  }

  Future<void> _onRemove(
    CartRemoveRequested event,
    Emitter<CartState> emit,
  ) async {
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
    _emitReady(emit);
    await _drain(emit);
  }

  void _onReset(CartResetRequested event, Emitter<CartState> emit) {
    _epoch++;
    _clearSession();
    emit(const CartInitial());
  }

  /// Applies a successful `get_cart` without clearing the queue.
  void _acceptSnapshot(List<CartLine> lines) {
    _confirmed = List<CartLine>.of(lines);
  }

  void _foldHeldAdds() {
    final held = List<CartAddRequested>.of(_heldAdds);
    _heldAdds.clear();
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
    return projectDisplayedCart(
      confirmed: _confirmed,
      actions: [?_inFlight, ..._pending],
    );
  }

  void _emitReady(Emitter<CartState> emit) {
    if (isClosed || emit.isDone) {
      return;
    }
    emit(
      CartReady(
        confirmed: List<CartLine>.unmodifiable(_confirmed),
        displayed: List<CartLine>.unmodifiable(_projected()),
        failure: _bannerFailure,
        awaitingReconciliation: _awaitingReconciliation,
      ),
    );
  }

  void _clearSession() {
    _confirmed = const [];
    _pending.clear();
    _inFlight = null;
    _heldAdds.clear();
    _bannerFailure = null;
    _storedMutationFailure = null;
    _awaitingReconciliation = false;
    _reconciliationInFlight = false;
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
        _emitReady(emit);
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
            _emitReady(emit);
          case Err(:final failure):
            final mutationFailure = failure;
            _storedMutationFailure = mutationFailure;
            _emitReady(emit);
            final refetch = await _getCart();
            if (_dropped(epoch, emit)) {
              return;
            }
            switch (refetch) {
              case Ok(:final value):
                _acceptSnapshot(value);
                _awaitingReconciliation = false;
                _bannerFailure = mutationFailure;
                _emitReady(emit);
              case Err(failure: final refreshFailure):
                _awaitingReconciliation = true;
                _bannerFailure = refreshFailure;
                _emitReady(emit);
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
          state is CartReady) {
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
