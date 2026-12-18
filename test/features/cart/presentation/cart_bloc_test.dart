import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/entities/cart_line_seed.dart';
import 'package:boson/features/cart/domain/repositories/cart_repository.dart';
import 'package:boson/features/cart/domain/use_cases/cart_use_cases.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/cart/presentation/bloc/cart_event.dart';
import 'package:boson/features/cart/presentation/bloc/cart_state.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCartRepository extends Mock implements CartRepository {}

const _a = 'a3000000-0000-4000-8000-000000000001';
const _b = 'a3000000-0000-4000-8000-000000000002';
const _c = 'a3000000-0000-4000-8000-000000000003';

const _seed = CartLineSeed(
  productId: 'a2000000-0000-4000-8000-000000000001',
  unitPricePiasters: 1000,
  name: 'Phone',
  color: 'Gray',
  storageOrSize: '128 GB',
  thumbnailPath: 'phones/1.png',
  stock: 8,
);

void main() {
  late _MockCartRepository repository;

  setUp(() {
    repository = _MockCartRepository();
  });

  CartBloc buildBloc() {
    return CartBloc(
      getCart: GetCart(repository),
      setCartQuantity: SetCartQuantity(repository),
      removeCartItem: RemoveCartItem(repository),
    );
  }

  group('optimistic success', () {
    test('a set shows the new quantity before the snapshot returns', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();
        _load(bloc, async, gates, [_line()]);

        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 4));
        _settle(async);

        final shown = _ready(bloc);
        expect(shown.confirmed, [_line()]);
        expect(shown.displayed, [_line(quantity: 4)]);
        expect(shown.failure, isNull);
        expect(gates.calls, ['set $_a 4']);

        gates.sets.single.complete(
          Ok([_line(quantity: 4, unitPricePiasters: 2000)]),
        );
        _settle(async);

        final confirmed = _ready(bloc);
        expect(confirmed.confirmed, [
          _line(quantity: 4, unitPricePiasters: 2000),
        ]);
        expect(confirmed.displayed, confirmed.confirmed);
        expect(confirmed.failure, isNull);
        _finish(bloc, async, gates);
      });
    });

    test('a seeded line keeps the seed until the snapshot replaces it', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();
        _load(bloc, async, gates, const []);

        bloc.add(_add(_a));
        _settle(async);

        final shown = _ready(bloc);
        expect(shown.confirmed, isEmpty);
        expect(shown.displayed.single.id, isEmpty);
        expect(shown.displayed.single.createdAt, DateTime.utc(0));
        expect(shown.displayed.single.unitPricePiasters, 1000);
        expect(shown.displayed.single.quantity, 1);

        gates.sets.single.complete(
          Ok([
            _line(
              id: 'a4000000-0000-4000-8000-000000000009',
              unitPricePiasters: 2500,
            ),
          ]),
        );
        _settle(async);

        expect(_ready(bloc).displayed, [
          _line(
            id: 'a4000000-0000-4000-8000-000000000009',
            unitPricePiasters: 2500,
          ),
        ]);
        _finish(bloc, async, gates);
      });
    });

    test('an add at the cap sends nothing', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();
        _load(bloc, async, gates, [_line(quantity: 10)]);

        bloc.add(_add(_a));
        _settle(async);

        expect(gates.calls, isEmpty);
        expect(_ready(bloc).displayed, [_line(quantity: 10)]);
        _finish(bloc, async, gates);
      });
    });

    test('an add that would pass 10 sends 10', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();
        _load(bloc, async, gates, [_line(quantity: 8)]);

        bloc.add(_add(_a, quantity: 5));
        _settle(async);

        expect(gates.calls, ['set $_a 10']);
        expect(_ready(bloc).displayed, [_line(quantity: 10)]);
        expect(_ready(bloc).confirmed, [_line(quantity: 8)]);
        _finish(bloc, async, gates);
      });
    });

    test('a set of the displayed quantity sends nothing', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();
        _load(bloc, async, gates, [_line(quantity: 2)]);

        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 2));
        _settle(async);

        expect(gates.calls, isEmpty);
        expect(_ready(bloc).displayed, [_line(quantity: 2)]);
        _finish(bloc, async, gates);
      });
    });
  });

  group('queue', () {
    test('later variants wait and then send in order', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();
        _load(bloc, async, gates, const []);

        bloc.add(_add(_a));
        bloc.add(_add(_b));
        bloc.add(_add(_c));
        _settle(async);

        expect(gates.calls, ['set $_a 1']);
        expect(_ready(bloc).displayed.map((line) => line.variantId), [
          _a,
          _b,
          _c,
        ]);

        gates.sets[0].complete(Ok([_line(variantId: _a)]));
        _settle(async);
        expect(gates.calls, ['set $_a 1', 'set $_b 1']);

        gates.sets[1].complete(
          Ok([_line(variantId: _a), _line(variantId: _b, id: _bId)]),
        );
        _settle(async);
        expect(gates.calls, ['set $_a 1', 'set $_b 1', 'set $_c 1']);
        _finish(bloc, async, gates);
      });
    });

    test('further sets of the in-flight variant collapse to the latest', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();
        _load(bloc, async, gates, [_line(quantity: 1)]);

        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 3));
        _settle(async);
        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 5));
        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 7));
        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 9));
        _settle(async);

        expect(gates.calls, ['set $_a 3']);
        expect(_ready(bloc).displayed.single.quantity, 9);

        gates.sets.single.complete(Ok([_line(quantity: 3)]));
        _settle(async);

        expect(gates.calls, ['set $_a 3', 'set $_a 9']);
        _finish(bloc, async, gates);
      });
    });

    test('a remove drops pending sets and is the next send', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();
        _load(bloc, async, gates, [_line(quantity: 1)]);

        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 4));
        _settle(async);
        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 6));
        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 8));
        bloc.add(const CartRemoveRequested(_a));
        _settle(async);

        expect(gates.calls, ['set $_a 4']);
        expect(_ready(bloc).displayed, isEmpty);

        gates.sets.single.complete(Ok([_line(quantity: 4)]));
        _settle(async);

        expect(gates.calls, ['set $_a 4', 'remove $_a']);
        _finish(bloc, async, gates);
      });
    });

    test('an add after a pending remove is sent after the remove', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();
        _load(bloc, async, gates, [_line(quantity: 1)]);

        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 4));
        _settle(async);
        bloc.add(const CartRemoveRequested(_a));
        bloc.add(_add(_a));
        _settle(async);

        expect(gates.calls, ['set $_a 4']);
        expect(_ready(bloc).displayed.single.id, isEmpty);
        expect(_ready(bloc).displayed.single.quantity, 1);

        gates.sets.single.complete(Ok([_line(quantity: 4)]));
        _settle(async);
        expect(gates.calls, ['set $_a 4', 'remove $_a']);

        gates.removes.single.complete(const Ok(<CartLine>[]));
        _settle(async);
        expect(gates.calls, ['set $_a 4', 'remove $_a', 'set $_a 1']);
        _finish(bloc, async, gates);
      });
    });
  });

  group('mutation failure', () {
    test('drops the failed action, refetches, and sends the queue', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();
        _load(bloc, async, gates, [_line(quantity: 1)]);

        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 5));
        _settle(async);
        bloc.add(_add(_b));
        _settle(async);

        gates.sets.first.complete(const Err(StockFailure()));
        _settle(async);

        final dropped = _ready(bloc);
        expect(dropped.displayed, [_line(quantity: 1), _pending(_b)]);
        expect(dropped.failure, isNull);

        gates.gets.last.complete(Ok([_line(quantity: 1)]));
        _settle(async);

        final recovered = _ready(bloc);
        expect(recovered.failure, const StockFailure());
        expect(recovered.awaitingReconciliation, isFalse);
        expect(recovered.displayed, [_line(quantity: 1), _pending(_b)]);
        expect(gates.calls, ['set $_a 5', 'set $_b 1']);

        gates.sets.last.complete(
          Ok([_line(quantity: 1), _line(variantId: _b, id: _bId)]),
        );
        _settle(async);

        final clean = _ready(bloc);
        expect(clean.failure, isNull);
        expect(clean.displayed, [
          _line(quantity: 1),
          _line(variantId: _b, id: _bId),
        ]);
        _finish(bloc, async, gates);
      });
    });

    test('a failed refetch pauses the queue until a later retry succeeds', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();
        _load(bloc, async, gates, [_line(quantity: 1)]);

        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 5));
        _settle(async);
        bloc.add(_add(_b));
        _settle(async);
        gates.sets.first.complete(const Err(StockFailure()));
        _settle(async);
        gates.gets.last.complete(const Err(NetworkFailure()));
        _settle(async);

        final paused = _ready(bloc);
        expect(paused.awaitingReconciliation, isTrue);
        expect(paused.failure, const NetworkFailure());
        expect(paused.confirmed, [_line(quantity: 1)]);
        expect(paused.displayed, [_line(quantity: 1), _pending(_b)]);
        expect(gates.calls, ['set $_a 5']);

        bloc.add(_add(_c));
        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 2));
        bloc.add(const CartRemoveRequested(_b));
        _settle(async);

        expect(bloc.state, same(paused));
        expect(gates.calls, ['set $_a 5']);
        expect(gates.removes, isEmpty);

        final failedRetry = gates.gets.length;
        bloc.add(const CartRetryRequested());
        _settle(async);
        gates.gets[failedRetry].complete(const Err(NetworkFailure()));
        _settle(async);

        final stillPaused = _ready(bloc);
        expect(stillPaused.awaitingReconciliation, isTrue);
        expect(stillPaused.displayed, paused.displayed);
        expect(stillPaused.confirmed, paused.confirmed);
        expect(gates.calls, ['set $_a 5']);

        final success = gates.gets.length;
        bloc.add(const CartRetryRequested());
        _settle(async);
        gates.gets[success].complete(
          Ok([_line(quantity: 1, unitPricePiasters: 2222)]),
        );
        _settle(async);

        final resumed = _ready(bloc);
        expect(resumed.awaitingReconciliation, isFalse);
        expect(resumed.failure, const StockFailure());
        expect(resumed.confirmed, [
          _line(quantity: 1, unitPricePiasters: 2222),
        ]);
        expect(resumed.displayed, [
          _line(quantity: 1, unitPricePiasters: 2222),
          _pending(_b),
        ]);
        expect(gates.calls, ['set $_a 5', 'set $_b 1']);
        _finish(bloc, async, gates);
      });
    });
  });

  group('initial load', () {
    test('an add waits and uses the loaded quantity', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();

        bloc.add(const CartLoadRequested());
        _settle(async);
        expect(bloc.state, const CartLoading());

        bloc.add(_add(_a));
        _settle(async);

        expect(gates.calls, isEmpty);
        expect(bloc.state, const CartLoading());

        gates.gets.single.complete(Ok([_line(quantity: 4)]));
        _settle(async);

        expect(gates.calls, ['set $_a 5']);
        expect(_ready(bloc).confirmed, [_line(quantity: 4)]);
        expect(_ready(bloc).displayed, [_line(quantity: 5)]);
        _finish(bloc, async, gates);
      });
    });

    test('same-variant adds held during the load coalesce', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();

        bloc.add(const CartLoadRequested());
        _settle(async);
        bloc.add(_add(_a));
        bloc.add(_add(_a));
        _settle(async);
        gates.gets.single.complete(const Ok(<CartLine>[]));
        _settle(async);

        expect(gates.calls, ['set $_a 2']);
        _finish(bloc, async, gates);
      });
    });

    test('a set during loading does not call setQuantity', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();

        bloc.add(const CartLoadRequested());
        _settle(async);
        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 9));
        _settle(async);

        expect(bloc.state, const CartLoading());
        expect(gates.calls, isEmpty);

        gates.gets.single.complete(Ok([_line(quantity: 2)]));
        _settle(async);

        expect(gates.calls, isEmpty);
        expect(_ready(bloc).confirmed, [_line(quantity: 2)]);
        expect(_ready(bloc).displayed, [_line(quantity: 2)]);
        _finish(bloc, async, gates);
      });
    });

    test('a remove during loading does not call removeItem', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();

        bloc.add(const CartLoadRequested());
        _settle(async);
        bloc.add(const CartRemoveRequested(_a));
        _settle(async);

        expect(bloc.state, const CartLoading());
        expect(gates.removes, isEmpty);
        expect(gates.calls, isEmpty);

        gates.gets.single.complete(Ok([_line(quantity: 2)]));
        _settle(async);

        expect(gates.removes, isEmpty);
        expect(gates.calls, isEmpty);
        expect(_ready(bloc).displayed, [_line(quantity: 2)]);
        _finish(bloc, async, gates);
      });
    });

    test('an add during a load failure stays held until retry succeeds', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();

        bloc.add(const CartLoadRequested());
        _settle(async);
        gates.gets.single.complete(const Err(NetworkFailure()));
        _settle(async);

        expect(bloc.state, const CartLoadFailure(NetworkFailure()));
        bloc.add(_add(_a));
        _settle(async);
        expect(gates.calls, isEmpty);

        bloc.add(const CartRetryRequested());
        _settle(async);
        expect(bloc.state, const CartLoading());
        gates.gets.last.complete(Ok([_line(quantity: 4)]));
        _settle(async);

        expect(gates.calls, ['set $_a 5']);
        _finish(bloc, async, gates);
      });
    });
  });

  group('sign-out and stale responses', () {
    test('reset drops a late mutation and the next load stands alone', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();
        _load(bloc, async, gates, [_line()]);

        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 4));
        _settle(async);
        bloc.add(const CartResetRequested());
        _settle(async);

        expect(bloc.state, const CartInitial());
        gates.sets.single.complete(
          Ok([_line(quantity: 9, unitPricePiasters: 9999)]),
        );
        _settle(async);
        expect(bloc.state, const CartInitial());

        bloc.add(const CartLoadRequested());
        _settle(async);
        gates.gets.last.complete(Ok([_line(quantity: 2)]));
        _settle(async);

        expect(_ready(bloc).displayed, [_line(quantity: 2)]);
        _finish(bloc, async, gates);
      });
    });

    test(
      'a load that finishes before the stale mutation keeps its snapshot',
      () {
        fakeAsync((async) {
          final gates = _Gates()..stub(repository);
          final bloc = buildBloc();
          _load(bloc, async, gates, [_line()]);

          bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 4));
          _settle(async);
          bloc.add(const CartResetRequested());
          _settle(async);
          bloc.add(const CartLoadRequested());
          _settle(async);
          bloc.add(_add(_b));
          gates.gets.last.complete(Ok([_line(quantity: 2)]));
          _settle(async);

          expect(_ready(bloc).confirmed, [_line(quantity: 2)]);
          expect(_ready(bloc).displayed, [_line(quantity: 2), _pending(_b)]);

          gates.sets.first.complete(
            Ok([_line(quantity: 9, unitPricePiasters: 9999)]),
          );
          _settle(async);

          expect(_ready(bloc).confirmed, [_line(quantity: 2)]);
          expect(gates.calls, ['set $_a 4', 'set $_b 1']);
          _finish(bloc, async, gates);
        });
      },
    );

    test(
      'a load response from before reset does not fill the next session',
      () {
        fakeAsync((async) {
          final gates = _Gates()..stub(repository);
          final bloc = buildBloc();

          bloc.add(const CartLoadRequested());
          _settle(async);
          bloc.add(const CartResetRequested());
          _settle(async);
          gates.gets.single.complete(Ok([_line(unitPricePiasters: 1111)]));
          _settle(async);

          expect(bloc.state, const CartInitial());
          bloc.add(const CartLoadRequested());
          _settle(async);
          gates.gets.last.complete(Ok([_line(quantity: 2)]));
          _settle(async);

          expect(_ready(bloc).displayed, [_line(quantity: 2)]);
          _finish(bloc, async, gates);
        });
      },
    );

    test('an older reconciliation does not replace a newer one', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(repository);
        final bloc = buildBloc();
        _load(bloc, async, gates, [_line(quantity: 1)]);

        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 5));
        _settle(async);
        bloc.add(_add(_b));
        _settle(async);
        gates.sets.first.complete(const Err(StockFailure()));
        _settle(async);
        gates.gets.last.complete(const Err(NetworkFailure()));
        _settle(async);

        final first = gates.gets.length;
        bloc.add(const CartRetryRequested());
        _settle(async);
        bloc.add(const CartRetryRequested());
        _settle(async);

        gates.gets[first].complete(Ok([_line(unitPricePiasters: 1111)]));
        _settle(async);

        expect(_ready(bloc).confirmed, [_line(quantity: 1)]);
        expect(_ready(bloc).awaitingReconciliation, isTrue);

        gates.gets[first + 1].complete(Ok([_line(unitPricePiasters: 2222)]));
        _settle(async);

        final resumed = _ready(bloc);
        expect(resumed.confirmed, [_line(unitPricePiasters: 2222)]);
        expect(resumed.awaitingReconciliation, isFalse);
        expect(resumed.failure, const StockFailure());
        expect(resumed.displayed, [
          _line(unitPricePiasters: 2222),
          _pending(_b),
        ]);
        _finish(bloc, async, gates);
      });
    });
  });
}

const _bId = 'a4000000-0000-4000-8000-000000000002';

CartAddRequested _add(String variantId, {int quantity = 1}) {
  return CartAddRequested(
    variantId: variantId,
    quantity: quantity,
    seed: _seed,
  );
}

CartLine _pending(String variantId) {
  return _line(id: '', variantId: variantId, createdAt: DateTime.utc(0));
}

CartLine _line({
  String id = 'a4000000-0000-4000-8000-000000000001',
  String variantId = _a,
  int quantity = 1,
  int unitPricePiasters = 1000,
  int stock = 8,
  DateTime? createdAt,
}) {
  return CartLine(
    id: id,
    createdAt: createdAt ?? DateTime.utc(2026, 6, 17),
    variantId: variantId,
    productId: _seed.productId,
    quantity: quantity,
    unitPricePiasters: unitPricePiasters,
    name: _seed.name,
    color: _seed.color,
    storageOrSize: _seed.storageOrSize,
    thumbnailPath: _seed.thumbnailPath,
    stock: stock,
    isAvailable: true,
    isShort: stock < quantity,
  );
}

CartReady _ready(CartBloc bloc) => bloc.state as CartReady;

void _load(CartBloc bloc, FakeAsync async, _Gates gates, List<CartLine> lines) {
  bloc.add(const CartLoadRequested());
  _settle(async);
  gates.gets.last.complete(Ok(lines));
  _settle(async);
}

void _settle(FakeAsync async) {
  async.flushMicrotasks();
  async.elapse(const Duration(milliseconds: 1));
  async.flushMicrotasks();
}

void _finish(CartBloc bloc, FakeAsync async, _Gates gates) {
  for (var pass = 0; pass < 8; pass++) {
    gates.release();
    async.flushMicrotasks();
  }
  unawaited(bloc.close());
  async.flushMicrotasks();
}

final class _Gates {
  final List<Completer<Result<List<CartLine>>>> gets = [];
  final List<Completer<Result<List<CartLine>>>> sets = [];
  final List<Completer<Result<List<CartLine>>>> removes = [];
  final List<String> calls = [];

  void stub(_MockCartRepository repository) {
    when(repository.getCart).thenAnswer((_) {
      final gate = Completer<Result<List<CartLine>>>();
      gets.add(gate);
      return gate.future;
    });
    when(
      () => repository.setQuantity(
        variantId: any(named: 'variantId'),
        quantity: any(named: 'quantity'),
      ),
    ).thenAnswer((invocation) {
      final variantId = invocation.namedArguments[#variantId]! as String;
      final quantity = invocation.namedArguments[#quantity]! as int;
      calls.add('set $variantId $quantity');
      final gate = Completer<Result<List<CartLine>>>();
      sets.add(gate);
      return gate.future;
    });
    when(() => repository.removeItem(variantId: any(named: 'variantId')))
        .thenAnswer((invocation) {
          final variantId = invocation.namedArguments[#variantId]! as String;
          calls.add('remove $variantId');
          final gate = Completer<Result<List<CartLine>>>();
          removes.add(gate);
          return gate.future;
        });
  }

  void release() {
    for (final gate in [...gets, ...sets, ...removes]) {
      if (!gate.isCompleted) {
        gate.complete(const Ok(<CartLine>[]));
      }
    }
  }
}
