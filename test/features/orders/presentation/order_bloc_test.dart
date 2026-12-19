import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/domain/repositories/order_repository.dart';
import 'package:boson/features/orders/domain/use_cases/order_use_cases.dart';
import 'package:boson/features/orders/presentation/bloc/order_bloc.dart';
import 'package:boson/features/orders/presentation/bloc/order_event.dart';
import 'package:boson/features/orders/presentation/bloc/order_state.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockOrderRepository extends Mock implements OrderRepository {}

const _keyA = 'a6400000-0000-4000-8000-000000000001';
const _keyB = 'a6400000-0000-4000-8000-000000000002';
const _orderId = 'a6000000-0000-4000-8000-000000000001';
const _total = CartTotal(subtotal: 40000, shipping: 5000, total: 45000);
const _empty = CartTotal(subtotal: 0, shipping: 0, total: 0);
const _changed = CartTotal(subtotal: 42000, shipping: 5000, total: 47000);

void main() {
  late _MockOrderRepository repository;
  late List<String> keys;

  setUp(() {
    repository = _MockOrderRepository();
    keys = [_keyA, _keyB];
  });

  OrderBloc buildBloc() {
    return OrderBloc(
      getCartTotal: GetCartTotal(repository),
      placeOrder: PlaceOrder(repository),
      getOrders: GetOrders(repository),
      getOrderDetails: GetOrderDetails(repository),
      cancelOrder: CancelOrder(repository),
      createIdempotencyKey: () => keys.removeAt(0),
    );
  }

  void stubTotal(Result<CartTotal> result) {
    when(repository.getCartTotal).thenAnswer((_) async => result);
  }

  void stubPlace(Result<String> result) {
    when(
      () => repository.placeOrder(
        expectedTotalPiasters: any(named: 'expectedTotalPiasters'),
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).thenAnswer((_) async => result);
  }

  Future<OrderBloc> openReady({CartTotal total = _total}) async {
    stubTotal(Ok(total));
    final bloc = buildBloc();
    bloc.add(const OrderCheckoutOpened());
    await pumpEventQueue();
    return bloc;
  }

  group('checkout open and close', () {
    test('open generates one key and loads the breakdown', () async {
      final bloc = await openReady();

      expect(
        bloc.state,
        const OrderCheckoutReady(idempotencyKey: _keyA, total: _total),
      );
      verify(repository.getCartTotal).called(1);
      await bloc.close();
    });

    test('open loads empty-cart zeros', () async {
      final bloc = await openReady(total: _empty);

      expect(
        bloc.state,
        const OrderCheckoutReady(idempotencyKey: _keyA, total: _empty),
      );
      await bloc.close();
    });

    test('re-open keeps the same key', () async {
      final bloc = await openReady();
      stubTotal(const Ok(_changed));

      bloc.add(const OrderCheckoutOpened());
      await pumpEventQueue();

      expect(
        bloc.state,
        const OrderCheckoutReady(idempotencyKey: _keyA, total: _changed),
      );
      expect(keys, [_keyB]);
      await bloc.close();
    });

    test(
      'settled close discards the key and a later open mints a new one',
      () async {
        final bloc = await openReady();

        bloc.add(const OrderCheckoutClosed());
        await pumpEventQueue();
        expect(bloc.state, const OrderInitial());

        stubTotal(const Ok(_total));
        bloc.add(const OrderCheckoutOpened());
        await pumpEventQueue();

        expect(
          bloc.state,
          const OrderCheckoutReady(idempotencyKey: _keyB, total: _total),
        );
        await bloc.close();
      },
    );

    test('total-load failure keeps the key', () async {
      stubTotal(const Err(NetworkFailure()));
      final bloc = buildBloc();
      bloc.add(const OrderCheckoutOpened());
      await pumpEventQueue();

      expect(
        bloc.state,
        const OrderCheckoutLoadFailure(
          idempotencyKey: _keyA,
          failure: NetworkFailure(),
        ),
      );

      stubTotal(const Ok(_total));
      bloc.add(const OrderTotalReloadRequested());
      await pumpEventQueue();

      expect(
        bloc.state,
        const OrderCheckoutReady(idempotencyKey: _keyA, total: _total),
      );
      expect(keys, [_keyB]);
      await bloc.close();
    });
  });

  group('stale totals', () {
    test('an older total does not overwrite a newer reload', () {
      fakeAsync((async) {
        final gates = <Completer<Result<CartTotal>>>[];
        when(repository.getCartTotal).thenAnswer((_) {
          final gate = Completer<Result<CartTotal>>();
          gates.add(gate);
          return gate.future;
        });
        final bloc = buildBloc();

        bloc.add(const OrderCheckoutOpened());
        async.flushMicrotasks();
        bloc.add(const OrderTotalReloadRequested());
        async.flushMicrotasks();

        gates[1].complete(const Ok(_changed));
        async.flushMicrotasks();
        expect(
          bloc.state,
          const OrderCheckoutReady(idempotencyKey: _keyA, total: _changed),
        );

        gates[0].complete(const Ok(_total));
        async.flushMicrotasks();
        expect(
          bloc.state,
          const OrderCheckoutReady(idempotencyKey: _keyA, total: _changed),
        );
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('overlapping open and reload keep one key and the latest total', () {
      fakeAsync((async) {
        final gates = <Completer<Result<CartTotal>>>[];
        when(repository.getCartTotal).thenAnswer((_) {
          final gate = Completer<Result<CartTotal>>();
          gates.add(gate);
          return gate.future;
        });
        final bloc = buildBloc();

        bloc.add(const OrderCheckoutOpened());
        async.flushMicrotasks();
        bloc.add(const OrderCheckoutOpened());
        async.flushMicrotasks();

        expect(gates, hasLength(2));
        gates[1].complete(const Ok(_changed));
        async.flushMicrotasks();
        gates[0].complete(const Ok(_total));
        async.flushMicrotasks();

        expect(
          bloc.state,
          const OrderCheckoutReady(idempotencyKey: _keyA, total: _changed),
        );
        expect(keys, [_keyB]);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('place start drops an in-flight total', () {
      fakeAsync((async) {
        final totalGate = Completer<Result<CartTotal>>();
        final placeGate = Completer<Result<String>>();
        when(repository.getCartTotal).thenAnswer((_) => totalGate.future);
        when(
          () => repository.placeOrder(
            expectedTotalPiasters: any(named: 'expectedTotalPiasters'),
            idempotencyKey: any(named: 'idempotencyKey'),
          ),
        ).thenAnswer((_) => placeGate.future);
        final bloc = buildBloc();

        bloc.add(const OrderCheckoutOpened());
        async.flushMicrotasks();
        bloc.add(const OrderPlaceRequested(45000));
        async.flushMicrotasks();

        expect(bloc.state, const OrderPlacing(idempotencyKey: _keyA));

        totalGate.complete(const Ok(_total));
        async.flushMicrotasks();
        expect(bloc.state, const OrderPlacing(idempotencyKey: _keyA));

        placeGate.complete(const Ok(_orderId));
        async.flushMicrotasks();
        expect(bloc.state, const OrderPlaceSuccess(_orderId));
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });
  });

  group('place', () {
    test('success emits the order id and discards the key', () async {
      final bloc = await openReady();
      stubPlace(const Ok(_orderId));

      bloc.add(const OrderPlaceRequested(45000));
      await pumpEventQueue();

      expect(bloc.state, const OrderPlaceSuccess(_orderId));
      verify(
        () => repository.placeOrder(
          expectedTotalPiasters: 45000,
          idempotencyKey: _keyA,
        ),
      ).called(1);

      stubTotal(const Ok(_total));
      bloc.add(const OrderCheckoutOpened());
      await pumpEventQueue();
      expect(
        bloc.state,
        const OrderCheckoutReady(idempotencyKey: _keyB, total: _total),
      );
      await bloc.close();
    });

    test('a second place while the first is in flight is dropped', () {
      fakeAsync((async) {
        stubTotal(const Ok(_total));
        final placeGate = Completer<Result<String>>();
        when(
          () => repository.placeOrder(
            expectedTotalPiasters: any(named: 'expectedTotalPiasters'),
            idempotencyKey: any(named: 'idempotencyKey'),
          ),
        ).thenAnswer((_) => placeGate.future);
        final bloc = buildBloc();

        bloc.add(const OrderCheckoutOpened());
        async.flushMicrotasks();
        bloc.add(const OrderPlaceRequested(45000));
        async.flushMicrotasks();
        bloc.add(const OrderPlaceRequested(45000));
        async.flushMicrotasks();

        verify(
          () => repository.placeOrder(
            expectedTotalPiasters: 45000,
            idempotencyKey: _keyA,
          ),
        ).called(1);

        placeGate.complete(const Ok(_orderId));
        async.flushMicrotasks();
        expect(bloc.state, const OrderPlaceSuccess(_orderId));
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('place with no checkout session is ignored', () async {
      stubPlace(const Ok(_orderId));
      final bloc = buildBloc();

      bloc.add(const OrderPlaceRequested(45000));
      await pumpEventQueue();

      expect(bloc.state, const OrderInitial());
      verifyNever(
        () => repository.placeOrder(
          expectedTotalPiasters: any(named: 'expectedTotalPiasters'),
          idempotencyKey: any(named: 'idempotencyKey'),
        ),
      );
      await bloc.close();
    });

    Future<void> expectPlaceFailure({
      required Failure failure,
      required bool uncertain,
      required bool reloadCart,
      required bool reloadTotal,
    }) async {
      final bloc = await openReady();
      stubPlace(Err(failure));

      bloc.add(const OrderPlaceRequested(45000));
      await pumpEventQueue();

      expect(
        bloc.state,
        OrderPlaceFailure(
          idempotencyKey: _keyA,
          failure: failure,
          total: _total,
          uncertain: uncertain,
          reloadCart: reloadCart,
          reloadTotal: reloadTotal,
        ),
      );
      await bloc.close();
    }

    test('network failure keeps the key and sets uncertain', () async {
      await expectPlaceFailure(
        failure: const NetworkFailure(),
        uncertain: true,
        reloadCart: true,
        reloadTotal: true,
      );
    });

    test('auth failure keeps the key', () async {
      await expectPlaceFailure(
        failure: const AuthFailure(),
        uncertain: false,
        reloadCart: false,
        reloadTotal: false,
      );
    });

    test('validation failure keeps the key', () async {
      await expectPlaceFailure(
        failure: const ValidationFailure(),
        uncertain: false,
        reloadCart: false,
        reloadTotal: false,
      );
    });

    test('server failure keeps the key', () async {
      await expectPlaceFailure(
        failure: const ServerFailure(),
        uncertain: false,
        reloadCart: false,
        reloadTotal: false,
      );
    });

    test('stock failure keeps the key and asks for a cart reload', () async {
      await expectPlaceFailure(
        failure: const StockFailure(),
        uncertain: false,
        reloadCart: true,
        reloadTotal: false,
      );
    });

    test(
      'price change keeps the key and asks to reload cart and total',
      () async {
        await expectPlaceFailure(
          failure: const PriceChangedFailure(),
          uncertain: false,
          reloadCart: true,
          reloadTotal: true,
        );
      },
    );

    test('unexpected failure keeps the key', () async {
      await expectPlaceFailure(
        failure: const UnexpectedFailure(),
        uncertain: false,
        reloadCart: false,
        reloadTotal: false,
      );
    });

    test('network failure does not place again on its own', () async {
      final bloc = await openReady();
      stubPlace(const Err(NetworkFailure()));

      bloc.add(const OrderPlaceRequested(45000));
      await pumpEventQueue();

      verify(
        () => repository.placeOrder(
          expectedTotalPiasters: 45000,
          idempotencyKey: _keyA,
        ),
      ).called(1);
      await bloc.close();
    });

    test('uncertain retry uses the original key when the total is 0', () async {
      final bloc = await openReady();
      stubPlace(const Err(NetworkFailure()));
      bloc.add(const OrderPlaceRequested(45000));
      await pumpEventQueue();

      stubTotal(const Ok(_empty));
      bloc.add(const OrderTotalReloadRequested());
      await pumpEventQueue();
      expect(
        bloc.state,
        const OrderCheckoutReady(
          idempotencyKey: _keyA,
          total: _empty,
          uncertain: true,
        ),
      );

      stubPlace(const Ok(_orderId));
      bloc.add(const OrderPlaceRequested(0));
      await pumpEventQueue();

      expect(bloc.state, const OrderPlaceSuccess(_orderId));
      verify(
        () => repository.placeOrder(
          expectedTotalPiasters: 0,
          idempotencyKey: _keyA,
        ),
      ).called(1);
      await bloc.close();
    });

    test('TOTAL_CHANGED keeps the key', () async {
      final bloc = await openReady();
      stubPlace(const Err(PriceChangedFailure()));

      bloc.add(const OrderPlaceRequested(45000));
      await pumpEventQueue();

      final failed = bloc.state as OrderPlaceFailure;
      expect(failed.idempotencyKey, _keyA);
      expect(failed.failure, const PriceChangedFailure());
      expect(keys, [_keyB]);
      await bloc.close();
    });
  });

  group('close during place', () {
    test('close during place keeps the key and stays placing', () {
      fakeAsync((async) {
        stubTotal(const Ok(_total));
        final placeGate = Completer<Result<String>>();
        when(
          () => repository.placeOrder(
            expectedTotalPiasters: any(named: 'expectedTotalPiasters'),
            idempotencyKey: any(named: 'idempotencyKey'),
          ),
        ).thenAnswer((_) => placeGate.future);
        final bloc = buildBloc();

        bloc.add(const OrderCheckoutOpened());
        async.flushMicrotasks();
        bloc.add(const OrderPlaceRequested(45000));
        async.flushMicrotasks();
        bloc.add(const OrderCheckoutClosed());
        async.flushMicrotasks();

        expect(
          bloc.state,
          const OrderPlacing(idempotencyKey: _keyA, total: _total),
        );

        bloc.add(const OrderCheckoutOpened());
        async.flushMicrotasks();
        bloc.add(const OrderPlaceRequested(45000));
        async.flushMicrotasks();
        verify(
          () => repository.placeOrder(
            expectedTotalPiasters: 45000,
            idempotencyKey: _keyA,
          ),
        ).called(1);
        expect(keys, [_keyB]);

        placeGate.complete(const Ok(_orderId));
        async.flushMicrotasks();
        expect(bloc.state, const OrderPlaceSuccess(_orderId));
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('network failure after close keeps the original key', () {
      fakeAsync((async) {
        stubTotal(const Ok(_total));
        final placeGate = Completer<Result<String>>();
        when(
          () => repository.placeOrder(
            expectedTotalPiasters: any(named: 'expectedTotalPiasters'),
            idempotencyKey: any(named: 'idempotencyKey'),
          ),
        ).thenAnswer((_) => placeGate.future);
        final bloc = buildBloc();

        bloc.add(const OrderCheckoutOpened());
        async.flushMicrotasks();
        bloc.add(const OrderPlaceRequested(45000));
        async.flushMicrotasks();
        bloc.add(const OrderCheckoutClosed());
        async.flushMicrotasks();

        placeGate.complete(const Err(NetworkFailure()));
        async.flushMicrotasks();

        expect(
          bloc.state,
          const OrderPlaceFailure(
            idempotencyKey: _keyA,
            failure: NetworkFailure(),
            total: _total,
            uncertain: true,
            reloadCart: true,
            reloadTotal: true,
          ),
        );
        expect(keys, [_keyB]);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('a definite failure after close discards the key', () {
      fakeAsync((async) {
        stubTotal(const Ok(_total));
        final placeGate = Completer<Result<String>>();
        when(
          () => repository.placeOrder(
            expectedTotalPiasters: any(named: 'expectedTotalPiasters'),
            idempotencyKey: any(named: 'idempotencyKey'),
          ),
        ).thenAnswer((_) => placeGate.future);
        final bloc = buildBloc();

        bloc.add(const OrderCheckoutOpened());
        async.flushMicrotasks();
        bloc.add(const OrderPlaceRequested(45000));
        async.flushMicrotasks();
        bloc.add(const OrderCheckoutClosed());
        async.flushMicrotasks();

        placeGate.complete(const Err(StockFailure()));
        async.flushMicrotasks();

        expect(bloc.state, const OrderInitial());
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });
  });

  group('sign-out', () {
    test('reset returns to initial and drops a late total', () {
      fakeAsync((async) {
        final gate = Completer<Result<CartTotal>>();
        when(repository.getCartTotal).thenAnswer((_) => gate.future);
        final bloc = buildBloc();

        bloc.add(const OrderCheckoutOpened());
        async.flushMicrotasks();
        bloc.add(const OrderResetRequested());
        async.flushMicrotasks();
        expect(bloc.state, const OrderInitial());

        gate.complete(const Ok(_total));
        async.flushMicrotasks();
        expect(bloc.state, const OrderInitial());
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('reset drops a late place, including one that was in flight', () {
      fakeAsync((async) {
        stubTotal(const Ok(_total));
        final placeGate = Completer<Result<String>>();
        when(
          () => repository.placeOrder(
            expectedTotalPiasters: any(named: 'expectedTotalPiasters'),
            idempotencyKey: any(named: 'idempotencyKey'),
          ),
        ).thenAnswer((_) => placeGate.future);
        final bloc = buildBloc();

        bloc.add(const OrderCheckoutOpened());
        async.flushMicrotasks();
        bloc.add(const OrderPlaceRequested(45000));
        async.flushMicrotasks();
        bloc.add(const OrderResetRequested());
        async.flushMicrotasks();
        expect(bloc.state, const OrderInitial());

        placeGate.complete(const Ok(_orderId));
        async.flushMicrotasks();
        expect(bloc.state, const OrderInitial());
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });
  });

  test('close finishes after droppable place', () async {
    stubTotal(const Ok(_total));
    stubPlace(const Ok(_orderId));
    final bloc = await openReady();
    bloc.add(const OrderPlaceRequested(45000));
    await pumpEventQueue();

    await bloc.close();
  });
}
