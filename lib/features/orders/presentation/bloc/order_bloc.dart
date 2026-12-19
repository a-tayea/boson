import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:boson/features/orders/domain/use_cases/order_use_cases.dart';
import 'package:boson/features/orders/presentation/bloc/order_event.dart';
import 'package:boson/features/orders/presentation/bloc/order_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Creates one checkout idempotency key.
///
/// Production uses uuid v4. Tests inject a fixed factory.
typedef CreateIdempotencyKey = String Function();

/// Rows kept from one history fetch. The read asks for one more row.
const ordersPageSize = 8;

/// App-level checkout session, order history, and order details.
///
/// Checkout, list, and details are sealed alternatives. The page composes
/// cart and profile. This bloc does not read those, does not refuse an
/// empty cart, and does not navigate. Place and cancel are [droppable].
/// A close during an in-flight place keeps the key until that call settles.
/// A details refresh does not discard a cancel that already started.
final class OrderBloc extends Bloc<OrderEvent, OrderState> {
  /// Starts at [OrderInitial]. Checkout, the list, or details dispatch a load.
  OrderBloc({
    required GetCartTotal getCartTotal,
    required PlaceOrder placeOrder,
    required GetOrders getOrders,
    required GetOrderDetails getOrderDetails,
    required CancelOrder cancelOrder,
    required CreateIdempotencyKey createIdempotencyKey,
  }) : super(const OrderInitial()) {
    _getCartTotal = getCartTotal;
    _placeOrder = placeOrder;
    _getOrders = getOrders;
    _getOrderDetails = getOrderDetails;
    _cancelOrder = cancelOrder;
    _createIdempotencyKey = createIdempotencyKey;
    on<OrderCheckoutOpened>(_onOpened);
    on<OrderCheckoutClosed>(_onClosed);
    on<OrderTotalReloadRequested>(_onReload);
    on<OrderPlaceRequested>(_onPlace, transformer: droppable());
    on<OrderListRequested>(_onListRequested);
    on<OrderListRefreshRequested>(_onListRefresh);
    on<OrderListLoadMore>(_onListLoadMore);
    on<OrderDetailsRequested>(_onDetailsRequested);
    on<OrderDetailsRefreshRequested>(_onDetailsRefresh);
    on<OrderCancelRequested>(_onCancel, transformer: droppable());
    on<OrderResetRequested>(_onReset);
  }

  late final GetCartTotal _getCartTotal;
  late final PlaceOrder _placeOrder;
  late final GetOrders _getOrders;
  late final GetOrderDetails _getOrderDetails;
  late final CancelOrder _cancelOrder;
  late final CreateIdempotencyKey _createIdempotencyKey;

  /// Bumped on a settled close and on sign-out so a late response is dropped.
  var _sessionEpoch = 0;

  /// Bumped on every accepted total load and when a place starts.
  ///
  /// Open and reload are different event types, so `restartable` cannot
  /// drop the older call. This counter is what keeps the latest total.
  var _totalGeneration = 0;

  /// Bumped when checkout, the list, details, or sign-out takes the bloc.
  ///
  /// A late history or details read is dropped when this moves. Cancel
  /// success does not use this counter to decide whether a refresh won.
  var _historyEpoch = 0;

  /// Bumped on every accepted first-page history load.
  var _listGeneration = 0;

  /// Bumped on every accepted details read.
  ///
  /// Cancel bumps this so an in-flight refresh cannot land after cancel
  /// starts. Cancel itself is not gated on this counter.
  var _detailsGeneration = 0;

  String? _key;
  CartTotal? _total;
  var _uncertain = false;
  var _placeInFlight = false;
  var _closeAfterPlace = false;
  var _cancelInFlight = false;
  String? _detailsOrderId;

  bool get _checkoutActive => _key != null || _placeInFlight;

  Future<void> _onOpened(
    OrderCheckoutOpened event,
    Emitter<OrderState> emit,
  ) async {
    if (_placeInFlight) {
      return;
    }
    _historyEpoch++;
    _detailsGeneration++;
    _cancelInFlight = false;
    _detailsOrderId = null;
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

  Future<void> _onListRequested(
    OrderListRequested event,
    Emitter<OrderState> emit,
  ) {
    return _loadList(emit, refreshing: false);
  }

  Future<void> _onListRefresh(
    OrderListRefreshRequested event,
    Emitter<OrderState> emit,
  ) {
    return _loadList(emit, refreshing: true);
  }

  Future<void> _loadList(
    Emitter<OrderState> emit, {
    required bool refreshing,
  }) async {
    if (_checkoutActive) {
      return;
    }
    final epoch = ++_historyEpoch;
    _detailsGeneration++;
    _cancelInFlight = false;
    _detailsOrderId = null;
    final generation = ++_listGeneration;
    final current = state;
    if (refreshing && current is OrderListReady) {
      emit(
        OrderListReady(
          orders: current.orders,
          hasMore: current.hasMore,
          generation: generation,
          refreshing: true,
        ),
      );
    } else if (refreshing && current is OrderListLoadMoreFailure) {
      emit(
        OrderListReady(
          orders: current.orders,
          hasMore: current.hasMore,
          generation: generation,
          refreshing: true,
        ),
      );
    } else {
      emit(const OrderListLoading());
    }
    final result = await _getOrders(offset: 0, limit: ordersPageSize + 1);
    if (_historyDropped(epoch, emit) || generation != _listGeneration) {
      return;
    }
    switch (result) {
      case Ok(:final value):
        final page = _pageOf(value);
        emit(
          OrderListReady(
            orders: page.orders,
            hasMore: page.hasMore,
            generation: generation,
          ),
        );
      case Err(:final failure):
        emit(OrderListFailure(failure));
    }
  }

  Future<void> _onListLoadMore(
    OrderListLoadMore event,
    Emitter<OrderState> emit,
  ) async {
    if (_checkoutActive) {
      return;
    }
    final current = state;
    final List<Order> loaded;
    final bool hasMore;
    final int generation;
    if (current is OrderListReady &&
        current.hasMore &&
        !current.loadingMore &&
        !current.refreshing) {
      loaded = current.orders;
      hasMore = current.hasMore;
      generation = current.generation;
    } else if (current is OrderListLoadMoreFailure && current.hasMore) {
      loaded = current.orders;
      hasMore = current.hasMore;
      generation = current.generation;
    } else {
      return;
    }
    final epoch = _historyEpoch;
    emit(
      OrderListReady(
        orders: loaded,
        hasMore: hasMore,
        generation: generation,
        loadingMore: true,
      ),
    );
    final result = await _getOrders(
      offset: loaded.length,
      limit: ordersPageSize + 1,
    );
    if (_historyDropped(epoch, emit) || generation != _listGeneration) {
      return;
    }
    switch (result) {
      case Ok(:final value):
        final page = _pageOf(value);
        emit(
          OrderListReady(
            orders: List<Order>.unmodifiable([...loaded, ...page.orders]),
            hasMore: page.hasMore,
            generation: generation,
          ),
        );
      case Err(:final failure):
        emit(
          OrderListLoadMoreFailure(
            orders: loaded,
            hasMore: hasMore,
            generation: generation,
            failure: failure,
          ),
        );
    }
  }

  Future<void> _onDetailsRequested(
    OrderDetailsRequested event,
    Emitter<OrderState> emit,
  ) {
    return _loadDetails(emit, orderId: event.orderId, refreshing: false);
  }

  Future<void> _onDetailsRefresh(
    OrderDetailsRefreshRequested event,
    Emitter<OrderState> emit,
  ) async {
    if (_cancelInFlight) {
      return;
    }
    final orderId = _detailsOrderId;
    if (orderId == null) {
      return;
    }
    await _loadDetails(emit, orderId: orderId, refreshing: true);
  }

  Future<void> _loadDetails(
    Emitter<OrderState> emit, {
    required String orderId,
    required bool refreshing,
  }) async {
    if (_checkoutActive) {
      return;
    }
    final epoch = ++_historyEpoch;
    final generation = ++_detailsGeneration;
    _detailsOrderId = orderId;
    final current = state;
    if (refreshing &&
        current is OrderDetailsReady &&
        current.order.id == orderId) {
      emit(
        OrderDetailsReady(
          order: current.order,
          cancelFailure: current.cancelFailure,
          refreshing: true,
        ),
      );
    } else {
      emit(OrderDetailsLoading(orderId));
    }
    final result = await _getOrderDetails(orderId);
    if (_detailsDropped(epoch, generation, emit)) {
      return;
    }
    switch (result) {
      case Ok(:final value):
        emit(OrderDetailsReady(order: value));
      case Err(failure: NotFoundFailure()):
        emit(OrderDetailsNotFound(orderId));
      case Err(:final failure):
        emit(OrderDetailsFailure(orderId: orderId, failure: failure));
    }
  }

  Future<void> _onCancel(
    OrderCancelRequested event,
    Emitter<OrderState> emit,
  ) async {
    if (_checkoutActive || _cancelInFlight) {
      return;
    }
    final current = state;
    if (current is! OrderDetailsReady || current.order.id != event.orderId) {
      return;
    }
    _cancelInFlight = true;
    // Drop any details read that started before this cancel. The cancel
    // result itself is not gated on [_detailsGeneration].
    _detailsGeneration++;
    final epoch = _historyEpoch;
    emit(OrderDetailsReady(order: current.order, cancelling: true));
    final result = await _cancelOrder(event.orderId);
    if (_historyDropped(epoch, emit)) {
      _cancelInFlight = false;
      return;
    }
    switch (result) {
      case Ok():
        await _reloadAfterCancel(emit, orderId: event.orderId, epoch: epoch);
      case Err(:final failure):
        if (failure is ValidationFailure) {
          await _reloadAfterCancel(
            emit,
            orderId: event.orderId,
            epoch: epoch,
            cancelFailure: failure,
          );
          return;
        }
        _cancelInFlight = false;
        emit(OrderDetailsReady(order: current.order, cancelFailure: failure));
    }
  }

  Future<void> _reloadAfterCancel(
    Emitter<OrderState> emit, {
    required String orderId,
    required int epoch,
    Failure? cancelFailure,
  }) async {
    final generation = ++_detailsGeneration;
    final result = await _getOrderDetails(orderId);
    _cancelInFlight = false;
    if (_detailsDropped(epoch, generation, emit)) {
      return;
    }
    switch (result) {
      case Ok(:final value):
        emit(OrderDetailsReady(order: value, cancelFailure: cancelFailure));
      case Err(failure: NotFoundFailure()):
        emit(OrderDetailsNotFound(orderId));
      case Err(:final failure):
        emit(OrderDetailsFailure(orderId: orderId, failure: failure));
    }
  }

  void _onReset(OrderResetRequested event, Emitter<OrderState> emit) {
    _placeInFlight = false;
    _cancelInFlight = false;
    _historyEpoch++;
    _listGeneration++;
    _detailsGeneration++;
    _detailsOrderId = null;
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

  bool _historyDropped(int epoch, Emitter<OrderState> emit) {
    return epoch != _historyEpoch || _checkoutActive || isClosed || emit.isDone;
  }

  bool _detailsDropped(int epoch, int generation, Emitter<OrderState> emit) {
    return _historyDropped(epoch, emit) || generation != _detailsGeneration;
  }
}

({List<Order> orders, bool hasMore}) _pageOf(List<Order> fetched) {
  if (fetched.length <= ordersPageSize) {
    return (orders: List<Order>.unmodifiable(fetched), hasMore: false);
  }
  return (
    orders: List<Order>.unmodifiable(fetched.sublist(0, ordersPageSize)),
    hasMore: true,
  );
}
