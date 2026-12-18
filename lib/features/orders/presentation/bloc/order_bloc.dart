import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/domain/use_cases/order_use_cases.dart';
import 'package:boson/features/orders/presentation/bloc/order_event.dart';
import 'package:boson/features/orders/presentation/bloc/order_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Creates one checkout idempotency key.
///
/// Production uses uuid v4. Tests inject a fixed factory.
typedef CreateIdempotencyKey = String Function();

/// App-level checkout session: server total, place, and the idempotency key.
///
/// The page composes cart and profile. This bloc does not read those, does
/// not refuse an empty cart, and does not navigate. Place is [droppable].
/// A close during an in-flight place keeps the key until that call settles.
final class OrderBloc extends Bloc<OrderEvent, OrderState> {
  /// Starts at [OrderInitial]. Checkout dispatches the open.
  OrderBloc({
    required GetCartTotal getCartTotal,
    required PlaceOrder placeOrder,
    required CreateIdempotencyKey createIdempotencyKey,
  }) : super(const OrderInitial()) {
    _getCartTotal = getCartTotal;
    _placeOrder = placeOrder;
    _createIdempotencyKey = createIdempotencyKey;
    on<OrderCheckoutOpened>(_onOpened);
    on<OrderCheckoutClosed>(_onClosed);
    on<OrderTotalReloadRequested>(_onReload);
    on<OrderPlaceRequested>(_onPlace, transformer: droppable());
    on<OrderResetRequested>(_onReset);
  }

  late final GetCartTotal _getCartTotal;
  late final PlaceOrder _placeOrder;
  late final CreateIdempotencyKey _createIdempotencyKey;

  /// Bumped on a settled close and on sign-out so a late response is dropped.
  var _sessionEpoch = 0;

  /// Bumped on every accepted total load and when a place starts.
  ///
  /// Open and reload are different event types, so `restartable` cannot
  /// drop the older call. This counter is what keeps the latest total.
  var _totalGeneration = 0;

  String? _key;
  CartTotal? _total;
  var _uncertain = false;
  var _placeInFlight = false;
  var _closeAfterPlace = false;

  Future<void> _onOpened(
    OrderCheckoutOpened event,
    Emitter<OrderState> emit,
  ) async {
    if (_placeInFlight) {
      return;
    }
    if (_key == null) {
      _key = _createIdempotencyKey();
      _total = null;
      _uncertain = false;
      _closeAfterPlace = false;
    }
    await _loadTotal(emit);
  }

  void _onClosed(OrderCheckoutClosed event, Emitter<OrderState> emit) {
    if (_placeInFlight) {
      _closeAfterPlace = true;
      return;
    }
    if (_key == null && state is OrderInitial) {
      return;
    }
    _discardSession(emit);
  }

  Future<void> _onReload(
    OrderTotalReloadRequested event,
    Emitter<OrderState> emit,
  ) async {
    if (_placeInFlight || _key == null) {
      return;
    }
    await _loadTotal(emit);
  }

  Future<void> _onPlace(
    OrderPlaceRequested event,
    Emitter<OrderState> emit,
  ) async {
    final key = _key;
    if (key == null || _placeInFlight) {
      return;
    }
    _placeInFlight = true;
    _totalGeneration++;
    final epoch = _sessionEpoch;
    emit(
      OrderPlacing(idempotencyKey: key, total: _total, uncertain: _uncertain),
    );
    final result = await _placeOrder(
      expectedTotalPiasters: event.expectedTotalPiasters,
      idempotencyKey: key,
    );
    _placeInFlight = false;
    if (_sessionDropped(epoch, emit)) {
      return;
    }
    switch (result) {
      case Ok(:final value):
        _clearSessionFields();
        emit(OrderPlaceSuccess(value));
      case Err(:final failure):
        _emitPlaceFailure(emit, key: key, failure: failure);
    }
  }

  void _onReset(OrderResetRequested event, Emitter<OrderState> emit) {
    _placeInFlight = false;
    _discardSession(emit);
  }

  Future<void> _loadTotal(Emitter<OrderState> emit) async {
    final key = _key;
    if (key == null) {
      return;
    }
    final epoch = _sessionEpoch;
    final generation = ++_totalGeneration;
    emit(OrderCheckoutLoading(idempotencyKey: key, uncertain: _uncertain));
    final result = await _getCartTotal();
    if (_totalDropped(epoch, generation, emit)) {
      return;
    }
    switch (result) {
      case Ok(:final value):
        _total = value;
        emit(
          OrderCheckoutReady(
            idempotencyKey: key,
            total: value,
            uncertain: _uncertain,
          ),
        );
      case Err(:final failure):
        emit(
          OrderCheckoutLoadFailure(
            idempotencyKey: key,
            failure: failure,
            total: _total,
            uncertain: _uncertain,
          ),
        );
    }
  }

  void _emitPlaceFailure(
    Emitter<OrderState> emit, {
    required String key,
    required Failure failure,
  }) {
    if (failure is NetworkFailure) {
      _uncertain = true;
      _closeAfterPlace = false;
      emit(
        OrderPlaceFailure(
          idempotencyKey: key,
          failure: failure,
          total: _total,
          uncertain: true,
          reloadCart: true,
          reloadTotal: true,
        ),
      );
      return;
    }
    if (_closeAfterPlace) {
      _discardSession(emit);
      return;
    }
    final reloadCart =
        failure is PriceChangedFailure || failure is StockFailure;
    final reloadTotal = failure is PriceChangedFailure;
    emit(
      OrderPlaceFailure(
        idempotencyKey: key,
        failure: failure,
        total: _total,
        uncertain: _uncertain,
        reloadCart: reloadCart,
        reloadTotal: reloadTotal,
      ),
    );
  }

  void _discardSession(Emitter<OrderState> emit) {
    _sessionEpoch++;
    _totalGeneration++;
    _clearSessionFields();
    emit(const OrderInitial());
  }

  void _clearSessionFields() {
    _key = null;
    _total = null;
    _uncertain = false;
    _closeAfterPlace = false;
  }

  bool _sessionDropped(int epoch, Emitter<OrderState> emit) {
    return epoch != _sessionEpoch || isClosed || emit.isDone;
  }

  bool _totalDropped(int epoch, int generation, Emitter<OrderState> emit) {
    return _sessionDropped(epoch, emit) || generation != _totalGeneration;
  }
}
