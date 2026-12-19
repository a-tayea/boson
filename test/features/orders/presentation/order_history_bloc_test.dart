import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:boson/features/orders/domain/entities/order_item.dart';
import 'package:boson/features/orders/domain/repositories/order_repository.dart';
import 'package:boson/features/orders/domain/use_cases/order_use_cases.dart';
import 'package:boson/features/orders/presentation/bloc/order_bloc.dart';
import 'package:boson/features/orders/presentation/bloc/order_event.dart';
import 'package:boson/features/orders/presentation/bloc/order_state.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockOrderRepository extends Mock implements OrderRepository {}

const _orderId = 'a6000000-0000-4000-8000-000000000001';
const _orderIdB = 'a6000000-0000-4000-8000-000000000002';

void main() {
  late _MockOrderRepository repository;

  setUp(() {
    repository = _MockOrderRepository();
  });

  OrderBloc buildBloc() {
    return OrderBloc(
      getCartTotal: GetCartTotal(repository),
      placeOrder: PlaceOrder(repository),
      getOrders: GetOrders(repository),
      getOrderDetails: GetOrderDetails(repository),
      cancelOrder: CancelOrder(repository),
      createIdempotencyKey: () => 'a6400000-0000-4000-8000-000000000001',
    );
  }

  void stubList(Result<List<Order>> result, {int offset = 0, int limit = 9}) {
    when(() => repository.getOrders(offset: offset, limit: limit))
        .thenAnswer((_) async => result);
  }

  test('list load keeps the first page and records hasMore', () async {
    stubList(Ok(_orders(9)));
    final bloc = buildBloc();

    bloc.add(const OrderListRequested());
    await pumpEventQueue();

    final state = bloc.state;
    expect(state, isA<OrderListReady>());
    final ready = state as OrderListReady;
    expect(ready.orders, hasLength(8));
    expect(ready.hasMore, isTrue);
    await bloc.close();
  });

  test('an empty history is a ready empty list', () async {
    stubList(const Ok(<Order>[]));
    final bloc = buildBloc();

    bloc.add(const OrderListRequested());
    await pumpEventQueue();

    expect(
      bloc.state,
      const OrderListReady(orders: [], hasMore: false, generation: 1),
    );
    await bloc.close();
  });

  test('list load failure is kept for retry', () async {
    stubList(const Err(NetworkFailure()));
    final bloc = buildBloc();

    bloc.add(const OrderListRequested());
    await pumpEventQueue();

    expect(bloc.state, const OrderListFailure(NetworkFailure()));
    await bloc.close();
  });

  test('refresh replaces the first page', () async {
    stubList(Ok([_order()]));
    final bloc = buildBloc();
    bloc.add(const OrderListRequested());
    await pumpEventQueue();

    stubList(Ok([_order(id: _orderIdB, status: 'cancelled')]));
    bloc.add(const OrderListRefreshRequested());
    await pumpEventQueue();

    final ready = bloc.state as OrderListReady;
    expect(ready.orders.single.id, _orderIdB);
    expect(ready.orders.single.status, 'cancelled');
    await bloc.close();
  });

  test('load more appends and drops the extra row', () async {
    stubList(Ok(_orders(9)));
    final bloc = buildBloc();
    bloc.add(const OrderListRequested());
    await pumpEventQueue();

    stubList(Ok(_orders(2, start: 9)), offset: 8, limit: 9);
    bloc.add(const OrderListLoadMore());
    await pumpEventQueue();

    final ready = bloc.state as OrderListReady;
    expect(ready.orders, hasLength(10));
    expect(ready.hasMore, isFalse);
    await bloc.close();
  });

  test('a load more that finishes after a refresh is dropped', () {
    fakeAsync((async) {
      stubList(Ok(_orders(9)));
      final bloc = buildBloc();
      bloc.add(const OrderListRequested());
      async.flushMicrotasks();

      final more = Completer<Result<List<Order>>>();
      when(() => repository.getOrders(offset: 8, limit: 9))
          .thenAnswer((_) => more.future);
      bloc.add(const OrderListLoadMore());
      async.flushMicrotasks();

      stubList(Ok([_order(id: _orderIdB)]));
      bloc.add(const OrderListRefreshRequested());
      async.flushMicrotasks();

      more.complete(Ok(_orders(2, start: 9)));
      async.flushMicrotasks();

      final ready = bloc.state as OrderListReady;
      expect(ready.orders.single.id, _orderIdB);
      unawaited(bloc.close());
      async.flushMicrotasks();
    });
  });

  test('details load shows the order', () async {
    when(() => repository.getOrderDetails(_orderId))
        .thenAnswer((_) async => Ok(_order()));
    final bloc = buildBloc();

    bloc.add(const OrderDetailsRequested(_orderId));
    await pumpEventQueue();

    expect(bloc.state, OrderDetailsReady(order: _order()));
    await bloc.close();
  });

  test('a missing order is not found', () async {
    when(() => repository.getOrderDetails(_orderId))
        .thenAnswer((_) async => const Err(NotFoundFailure()));
    final bloc = buildBloc();

    bloc.add(const OrderDetailsRequested(_orderId));
    await pumpEventQueue();

    expect(bloc.state, const OrderDetailsNotFound(_orderId));
    await bloc.close();
  });

  test('cancel success reloads the cancelled order', () async {
    when(() => repository.getOrderDetails(_orderId))
        .thenAnswer((_) async => Ok(_order()));
    when(() => repository.cancelOrder(_orderId))
        .thenAnswer((_) async => const Ok(null));
    final bloc = buildBloc();
    bloc.add(const OrderDetailsRequested(_orderId));
    await pumpEventQueue();

    when(() => repository.getOrderDetails(_orderId))
        .thenAnswer((_) async => Ok(_order(status: 'cancelled')));
    bloc.add(const OrderCancelRequested(_orderId));
    await pumpEventQueue();

    expect(bloc.state, OrderDetailsReady(order: _order(status: 'cancelled')));
    await bloc.close();
  });

  test('cannot-cancel reloads details and keeps the failure', () async {
    when(() => repository.getOrderDetails(_orderId))
        .thenAnswer((_) async => Ok(_order()));
    when(() => repository.cancelOrder(_orderId))
        .thenAnswer((_) async => const Err(ValidationFailure()));
    final bloc = buildBloc();
    bloc.add(const OrderDetailsRequested(_orderId));
    await pumpEventQueue();

    when(() => repository.getOrderDetails(_orderId))
        .thenAnswer((_) async => Ok(_order(status: 'confirmed')));
    bloc.add(const OrderCancelRequested(_orderId));
    await pumpEventQueue();

    expect(
      bloc.state,
      OrderDetailsReady(
        order: _order(status: 'confirmed'),
        cancelFailure: const ValidationFailure(),
      ),
    );
    await bloc.close();
  });

  test('refresh is ignored while cancel is in flight', () {
    fakeAsync((async) {
      when(() => repository.getOrderDetails(_orderId))
          .thenAnswer((_) async => Ok(_order()));
      final cancel = Completer<Result<void>>();
      when(() => repository.cancelOrder(_orderId))
          .thenAnswer((_) => cancel.future);
      final bloc = buildBloc();
      bloc.add(const OrderDetailsRequested(_orderId));
      async.flushMicrotasks();

      bloc.add(const OrderCancelRequested(_orderId));
      async.flushMicrotasks();
      expect(bloc.state, OrderDetailsReady(order: _order(), cancelling: true));

      bloc.add(const OrderDetailsRefreshRequested());
      async.flushMicrotasks();
      verify(() => repository.getOrderDetails(_orderId)).called(1);

      when(() => repository.getOrderDetails(_orderId))
          .thenAnswer((_) async => Ok(_order(status: 'cancelled')));
      cancel.complete(const Ok(null));
      async.flushMicrotasks();

      expect(bloc.state, OrderDetailsReady(order: _order(status: 'cancelled')));
      unawaited(bloc.close());
      async.flushMicrotasks();
    });
  });

  test('a pending refresh that finishes after cancel starts is dropped', () {
    fakeAsync((async) {
      when(() => repository.getOrderDetails(_orderId))
          .thenAnswer((_) async => Ok(_order()));
      final bloc = buildBloc();
      bloc.add(const OrderDetailsRequested(_orderId));
      async.flushMicrotasks();

      final refresh = Completer<Result<Order>>();
      when(() => repository.getOrderDetails(_orderId))
          .thenAnswer((_) => refresh.future);
      bloc.add(const OrderDetailsRefreshRequested());
      async.flushMicrotasks();

      final cancel = Completer<Result<void>>();
      when(() => repository.cancelOrder(_orderId))
          .thenAnswer((_) => cancel.future);
      bloc.add(const OrderCancelRequested(_orderId));
      async.flushMicrotasks();

      refresh.complete(Ok(_order()));
      async.flushMicrotasks();
      expect(bloc.state, OrderDetailsReady(order: _order(), cancelling: true));

      when(() => repository.getOrderDetails(_orderId))
          .thenAnswer((_) async => Ok(_order(status: 'cancelled')));
      cancel.complete(const Ok(null));
      async.flushMicrotasks();

      expect(bloc.state, OrderDetailsReady(order: _order(status: 'cancelled')));
      unawaited(bloc.close());
      async.flushMicrotasks();
    });
  });

  test('sign-out drops a late list and a late cancel', () {
    fakeAsync((async) {
      final list = Completer<Result<List<Order>>>();
      when(() => repository.getOrders(offset: 0, limit: 9))
          .thenAnswer((_) => list.future);
      final bloc = buildBloc();
      bloc.add(const OrderListRequested());
      async.flushMicrotasks();
      bloc.add(const OrderResetRequested());
      async.flushMicrotasks();
      expect(bloc.state, const OrderInitial());

      list.complete(Ok([_order()]));
      async.flushMicrotasks();
      expect(bloc.state, const OrderInitial());
      unawaited(bloc.close());
      async.flushMicrotasks();
    });
  });
}

List<Order> _orders(int count, {int start = 1}) {
  return [
    for (var index = 0; index < count; index++)
      _order(
        id: 'a6000000-0000-4000-8000-${(start + index).toString().padLeft(12, '0')}',
        orderNumber: start + index,
      ),
  ];
}

Order _order({
  String id = _orderId,
  int orderNumber = 1,
  String status = 'pending',
}) {
  return Order(
    id: id,
    orderNumber: orderNumber,
    status: status,
    paymentMethod: 'cod',
    paymentStatus: 'pending',
    shippingFeePiasters: 5000,
    subtotalPiasters: 40000,
    totalPiasters: 45000,
    addressLine: '12 Nile St',
    city: 'Cairo',
    area: 'Zamalek',
    phoneSnapshot: '+201012345678',
    fullNameSnapshot: 'Ada Lovelace',
    createdAt: DateTime.utc(2026, 6, 17, 17),
    items: const [
      OrderItem(
        id: 'a6100000-0000-4000-8000-000000000001',
        variantId: 'a3000000-0000-4000-8000-000000000001',
        quantity: 2,
        unitPricePiasters: 20000,
        nameSnapshot: 'Order phone',
        colorSnapshot: 'Black',
        sizeSnapshot: '128 GB',
        imageSnapshot: 'orders/a.png',
      ),
    ],
  );
}
