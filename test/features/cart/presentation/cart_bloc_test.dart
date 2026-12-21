import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/entities/cart_line_seed.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_merge_result.dart';
import 'package:boson/features/cart/domain/repositories/cart_repository.dart';
import 'package:boson/features/cart/domain/use_cases/cart_use_cases.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/cart/presentation/bloc/cart_event.dart';
import 'package:boson/features/cart/presentation/bloc/cart_state.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCartRepository extends Mock implements CartRepository {}

class _MockCatalogRepository extends Mock implements CatalogRepository {}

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
  late _MockCatalogRepository catalog;

  setUpAll(() {
    registerFallbackValue(<GuestCartItem>[]);
    registerFallbackValue(<String>[]);
  });

  setUp(() {
    repository = _MockCartRepository();
    catalog = _MockCatalogRepository();
    when(() => catalog.getVariantsByIds(any()))
        .thenAnswer((_) async => const Ok(<ProductVariantListing>[]));
  });

  CartBloc buildBloc() {
    return CartBloc(
      getCart: GetCart(repository),
      setCartQuantity: SetCartQuantity(repository),
      removeCartItem: RemoveCartItem(repository),
      readGuestCart: ReadGuestCart(repository),
      writeGuestCart: WriteGuestCart(repository),
      clearGuestCart: ClearGuestCart(repository),
      flushGuestWrites: FlushGuestWrites(repository),
      mergeGuestCart: MergeGuestCart(repository),
      getVariantsByIds: GetVariantsByIds(catalog),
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

        expect(_ready(bloc).isGuest, isTrue);
        expect(_ready(bloc).displayed, isEmpty);
        gates.sets.single.complete(
          Ok([_line(quantity: 9, unitPricePiasters: 9999)]),
        );
        _settle(async);
        expect(_ready(bloc).isGuest, isTrue);
        expect(_ready(bloc).displayed, isEmpty);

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

          expect(_ready(bloc).isGuest, isTrue);
          expect(_ready(bloc).displayed, isEmpty);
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

  group('guest hydration and mutations', () {
    test('guest load hydrates in stored order and prunes missing ids', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [
            const GuestCartItem(variantId: _b, qty: 2),
            const GuestCartItem(variantId: _a, qty: 1),
            const GuestCartItem(variantId: _c, qty: 1),
          ]
          ..listings = [_listing(_a), _listing(_b, stock: 4)];
        store.stub(repository, catalog);
        final bloc = buildBloc();

        bloc.add(const CartAuthChanged(isAuthenticated: false));
        _settle(async);

        final ready = _ready(bloc);
        expect(ready.isGuest, isTrue);
        expect(ready.displayed.map((line) => line.variantId), [_b, _a]);
        expect(ready.displayed.first.quantity, 2);
        expect(ready.displayed.first.id, isEmpty);
        expect(ready.displayed.first.createdAt, DateTime.utc(0));
        expect(store.writes.single, [
          const GuestCartItem(variantId: _b, qty: 2),
          const GuestCartItem(variantId: _a, qty: 1),
        ]);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('guest add set and remove update memory immediately and persist', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a, stock: 4)];
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        store.gateWrites = true;
        bloc.add(_add(_a, quantity: 2));
        _settle(async);

        expect(_ready(bloc).displayed.single.quantity, 3);
        expect(store.writeGates, hasLength(1));

        store.writeGates.single.complete(const Ok<void>(null));
        _settle(async);
        expect(store.items.single.qty, 3);

        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 9));
        _settle(async);
        expect(_ready(bloc).displayed.single.quantity, 4);
        store.writeGates.last.complete(const Ok<void>(null));
        _settle(async);

        bloc.add(_add(_a));
        _settle(async);
        expect(_ready(bloc).displayed.single.quantity, 4);
        expect(store.writeGates, hasLength(2));

        bloc.add(const CartRemoveRequested(_a));
        _settle(async);
        expect(_ready(bloc).displayed, isEmpty);
        store.writeGates.last.complete(const Ok<void>(null));
        _settle(async);
        expect(store.items, isEmpty);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('a 51st distinct guest line is refused', () {
      fakeAsync((async) {
        final ids = [
          for (var i = 0; i < 50; i++)
            'a3000000-0000-4000-8000-${i.toString().padLeft(12, '0')}',
        ];
        final store = _GuestStore()
          ..items = [for (final id in ids) GuestCartItem(variantId: id, qty: 1)]
          ..listings = [for (final id in ids) _listing(id)];
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(_add('a3000000-0000-4000-8000-000000000099'));
        _settle(async);

        final ready = _ready(bloc);
        expect(ready.displayed, hasLength(50));
        expect(ready.failure, const ValidationFailure());
        expect(ready.guestLineCapReached, isTrue);
        expect(ready.persistFailed, isFalse);
        expect(store.writes, isEmpty);

        bloc.add(const CartRemoveRequested(_a));
        _settle(async);
        expect(_ready(bloc).guestLineCapReached, isFalse);
        expect(_ready(bloc).displayed, hasLength(49));
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test(
      'persist failure keeps memory and Retry stores the latest snapshot',
      () {
        fakeAsync((async) {
          final store = _GuestStore()
            ..items = [const GuestCartItem(variantId: _a, qty: 1)]
            ..listings = [_listing(_a)]
            ..writeResult = const Err(UnexpectedFailure());
          store.stub(repository, catalog);
          final bloc = buildBloc();
          _loadGuest(bloc, async);

          bloc.add(_add(_a));
          _settle(async);

          final failed = _ready(bloc);
          expect(failed.displayed.single.quantity, 2);
          expect(failed.persistFailed, isTrue);
          expect(store.items.single.qty, 1);

          store.writeResult = const Ok<void>(null);
          bloc.add(const CartRetryRequested());
          _settle(async);

          expect(_ready(bloc).persistFailed, isFalse);
          expect(store.items.single.qty, 2);
          unawaited(bloc.close());
          async.flushMicrotasks();
        });
      },
    );

    test('a later guest write after a failed persist clears the error', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..writeResult = const Err(UnexpectedFailure());
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(_add(_a));
        _settle(async);
        expect(_ready(bloc).persistFailed, isTrue);

        store.writeResult = const Ok<void>(null);
        bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 3));
        _settle(async);

        expect(_ready(bloc).persistFailed, isFalse);
        expect(_ready(bloc).displayed.single.quantity, 3);
        expect(store.items.single.qty, 3);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('a guest add before hydration waits, then applies after load', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..gateCatalog = true;
        store.stub(repository, catalog);
        final bloc = buildBloc();

        bloc.add(const CartAuthChanged(isAuthenticated: false));
        _settle(async);
        expect(bloc.state, const CartLoading());

        bloc.add(_add(_a));
        _settle(async);
        expect(store.writes, isEmpty);

        store.catalogGate!.complete(Ok([_listing(_a)]));
        _settle(async);

        expect(_ready(bloc).displayed.single.quantity, 2);
        expect(store.items.single.qty, 2);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('guest hydration failure keeps a held add until Retry succeeds', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..catalogResult = const Err(NetworkFailure());
        store.stub(repository, catalog);
        final bloc = buildBloc();

        bloc.add(const CartAuthChanged(isAuthenticated: false));
        _settle(async);
        expect(bloc.state, const CartLoadFailure(NetworkFailure()));

        bloc.add(_add(_a));
        _settle(async);
        expect(store.items.single.qty, 1);

        store.catalogResult = Ok([_listing(_a)]);
        bloc.add(const CartRetryRequested());
        _settle(async);

        expect(_ready(bloc).displayed.single.quantity, 2);
        expect(store.items.single.qty, 2);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });
  });

  group('held adds across session changes', () {
    test(
      'sign-in during guest hydration persists the held add, then merges it',
      () {
        fakeAsync((async) {
          final store = _GuestStore()
            ..items = [const GuestCartItem(variantId: _a, qty: 1)]
            ..listings = [_listing(_a)]
            ..gateCatalog = true
            ..mergeCart = [_line(quantity: 2)];
          store.stub(repository, catalog);
          final bloc = buildBloc();

          bloc.add(const CartAuthChanged(isAuthenticated: false));
          _settle(async);
          bloc.add(_add(_a));
          _settle(async);

          bloc.add(const CartAuthChanged(isAuthenticated: true));
          _settle(async);

          expect(store.writes.single, [
            const GuestCartItem(variantId: _a, qty: 2),
          ]);
          expect(store.merges.single, [
            const GuestCartItem(variantId: _a, qty: 2),
          ]);
          expect(_ready(bloc).isGuest, isFalse);
          expect(_ready(bloc).displayed, [_line(quantity: 2)]);

          store.catalogGate!.complete(Ok([_listing(_a)]));
          _settle(async);
          expect(_ready(bloc).displayed, [_line(quantity: 2)]);
          expect(_ready(bloc).isGuest, isFalse);
          unawaited(bloc.close());
          async.flushMicrotasks();
        });
      },
    );

    test(
      'sign-out during guest hydration persists the held add, then reloads it',
      () {
        fakeAsync((async) {
          final store = _GuestStore()
            ..items = [const GuestCartItem(variantId: _a, qty: 1)]
            ..listings = [_listing(_a)]
            ..gateCatalog = true;
          store.stub(repository, catalog);
          final bloc = buildBloc();

          bloc.add(const CartAuthChanged(isAuthenticated: false));
          _settle(async);
          bloc.add(_add(_a));
          _settle(async);

          store.gateCatalog = false;
          bloc.add(const CartResetRequested());
          _settle(async);

          expect(store.items.single.qty, 2);
          expect(_ready(bloc).isGuest, isTrue);
          expect(_ready(bloc).displayed.single.quantity, 2);

          store.catalogGate!.complete(Ok([_listing(_a)]));
          _settle(async);
          expect(_ready(bloc).displayed.single.quantity, 2);
          unawaited(bloc.close());
          async.flushMicrotasks();
        });
      },
    );

    test('persist failure of a held add on sign-in keeps the add and does not merge', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..gateCatalog = true
          ..writeResult = const Err(UnexpectedFailure());
        store.stub(repository, catalog);
        final bloc = buildBloc();

        bloc.add(const CartAuthChanged(isAuthenticated: false));
        _settle(async);
        bloc.add(_add(_a));
        _settle(async);
        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);
        store.gateCatalog = false;
        store.catalogGate?.complete(Ok([_listing(_a)]));
        _settle(async);

        expect(store.merges, isEmpty);
        expect(store.getCartCalls, 0);
        expect(store.items.single.qty, 1);
        expect(_ready(bloc).persistFailed, isTrue);

        store.writeResult = const Ok<void>(null);
        store.gateCatalog = false;
        store.mergeCart = [_line(quantity: 2)];
        bloc.add(const CartRetryRequested());
        _settle(async);

        expect(store.writes.last, [const GuestCartItem(variantId: _a, qty: 2)]);
        expect(store.merges.single.single.qty, 2);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test(
      'auth entry sets isSyncing before held-add persist and ignores mutations',
      () {
        fakeAsync((async) {
          final store = _GuestStore()
            ..items = [const GuestCartItem(variantId: _a, qty: 1)]
            ..listings = [_listing(_a)]
            ..gateCatalog = true
            ..gateWrites = true
            ..mergeCart = [_line(quantity: 2)];
          store.stub(repository, catalog);
          final bloc = buildBloc();

          bloc.add(const CartAuthChanged(isAuthenticated: false));
          _settle(async);
          bloc.add(_add(_a));
          _settle(async);

          bloc.add(const CartAuthChanged(isAuthenticated: true));
          _settle(async);

          expect(store.writeGates, hasLength(1));
          bloc.add(_add(_b));
          bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 4));
          bloc.add(const CartRemoveRequested(_a));
          bloc.add(const CartAuthChanged(isAuthenticated: true));
          _settle(async);

          expect(store.writes, hasLength(1));
          expect(store.merges, isEmpty);

          store.gateCatalog = false;
          store.writeGates.single.complete(const Ok<void>(null));
          _settle(async);

          expect(store.merges, hasLength(1));
          expect(store.merges.single.single.qty, 2);
          unawaited(bloc.close());
          async.flushMicrotasks();
        });
      },
    );

    test('reset during held-add persist reloads the guest cart and stale entry stops', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..gateCatalog = true
          ..gateWrites = true
          ..mergeCart = [_line(quantity: 2)];
        store.stub(repository, catalog);
        final bloc = buildBloc();

        bloc.add(const CartAuthChanged(isAuthenticated: false));
        _settle(async);
        bloc.add(_add(_a));
        _settle(async);
        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);
        expect(store.writeGates, hasLength(1));

        store.gateCatalog = false;
        bloc.add(const CartResetRequested());
        _settle(async);

        store.writeGates.single.complete(const Ok<void>(null));
        _settle(async);

        expect(store.merges, isEmpty);
        expect(store.clearCalls, 0);
        expect(store.items.single.qty, 2);
        expect(_ready(bloc).isGuest, isTrue);
        expect(_ready(bloc).displayed.single.quantity, 2);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('reset after a successful held-add persist keeps the add once', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..gateCatalog = true
          ..mergeCart = [_line(quantity: 2)];
        store.stub(repository, catalog);
        final bloc = buildBloc();

        bloc.add(const CartAuthChanged(isAuthenticated: false));
        _settle(async);
        bloc.add(_add(_a));
        _settle(async);
        store.gateMerge = true;
        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);

        expect(store.items.single.qty, 2);
        expect(store.merges, hasLength(1));
        store.gateCatalog = false;
        bloc.add(const CartResetRequested());
        _settle(async);
        store.mergeGate!.complete(
          Ok(
            GuestCartMergeResult(
              cart: [_line(quantity: 2)],
              adjusted: const [],
              removed: const [],
            ),
          ),
        );
        _settle(async);

        expect(store.items.single.qty, 2);
        expect(_ready(bloc).displayed.single.quantity, 2);
        expect(store.clearCalls, 0);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('reset after a failed held-add persist rewrites the same intended snapshot', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..gateCatalog = true
          ..writeResult = const Err(UnexpectedFailure());
        store.stub(repository, catalog);
        final bloc = buildBloc();

        bloc.add(const CartAuthChanged(isAuthenticated: false));
        _settle(async);
        bloc.add(_add(_a));
        _settle(async);
        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);
        expect(store.writes.single.single.qty, 2);

        store.gateCatalog = false;
        store.writeResult = const Err(UnexpectedFailure());
        bloc.add(const CartResetRequested());
        _settle(async);

        expect(store.writes.last.single.qty, 2);
        expect(store.items.single.qty, 1);
        expect(_ready(bloc).persistFailed, isTrue);
        expect(_ready(bloc).displayed.single.quantity, 2);

        store.writeResult = const Ok<void>(null);
        bloc.add(const CartRetryRequested());
        _settle(async);

        expect(store.items.single.qty, 2);
        expect(_ready(bloc).displayed.single.quantity, 2);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test(
      'a stale auth-entry persist after reset does not consume the ledger',
      () {
        fakeAsync((async) {
          final store = _GuestStore()
            ..items = [const GuestCartItem(variantId: _a, qty: 1)]
            ..listings = [_listing(_a)]
            ..gateCatalog = true
            ..gateWrites = true;
          store.stub(repository, catalog);
          final bloc = buildBloc();

          bloc.add(const CartAuthChanged(isAuthenticated: false));
          _settle(async);
          bloc.add(_add(_a));
          _settle(async);
          bloc.add(const CartAuthChanged(isAuthenticated: true));
          _settle(async);

          store.gateCatalog = false;
          bloc.add(const CartResetRequested());
          _settle(async);
          expect(store.writeGates, hasLength(1));

          store.writeGates.single.complete(const Ok<void>(null));
          _settle(async);

          expect(store.items.single.qty, 2);
          expect(_ready(bloc).displayed.single.quantity, 2);
          unawaited(bloc.close());
          async.flushMicrotasks();
        });
      },
    );

    test(
      'a held guest add is not folded into a later authenticated get_cart',
      () {
        fakeAsync((async) {
          final store = _GuestStore()
            ..items = const []
            ..listings = [_listing(_a)]
            ..gateCatalog = true
            ..cartLines = [_line(quantity: 4)];
          store.stub(repository, catalog);
          final bloc = buildBloc();

          bloc.add(const CartAuthChanged(isAuthenticated: false));
          _settle(async);
          bloc.add(_add(_a));
          _settle(async);
          store.gateCatalog = false;
          bloc.add(const CartAuthChanged(isAuthenticated: true));
          _settle(async);

          expect(store.merges.single.single.qty, 1);
          expect(store.setCalls, isEmpty);
          expect(_ready(bloc).isGuest, isFalse);
          unawaited(bloc.close());
          async.flushMicrotasks();
        });
      },
    );
  });

  group('auth entry, merge, and clear', () {
    test('signed-out CartAuthChanged loads the guest cart', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)];
        store.stub(repository, catalog);
        final bloc = buildBloc();

        bloc.add(const CartAuthChanged(isAuthenticated: false));
        _settle(async);

        expect(_ready(bloc).isGuest, isTrue);
        expect(_ready(bloc).displayed.single.variantId, _a);
        expect(store.getCartCalls, 0);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('an empty persisted guest cart still loads get_cart', () {
      fakeAsync((async) {
        final store = _GuestStore()..cartLines = [_line(quantity: 3)];
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);

        expect(store.getCartCalls, 1);
        expect(store.merges, isEmpty);
        expect(_ready(bloc).isGuest, isFalse);
        expect(_ready(bloc).displayed, [_line(quantity: 3)]);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('a non-empty persisted guest cart merges', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..mergeCart = [_line(quantity: 1)];
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);

        expect(store.merges, hasLength(1));
        expect(store.clearCalls, 1);
        expect(store.items, isEmpty);
        expect(_ready(bloc).isGuest, isFalse);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('auth entry waits for an in-flight guest persist, then merges that snapshot', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..gateWrites = true
          ..mergeCart = [_line(quantity: 2)];
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(_add(_a));
        _settle(async);
        expect(_ready(bloc).displayed.single.quantity, 2);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);
        expect(_ready(bloc).isSyncing, isTrue);
        expect(store.merges, isEmpty);

        store.writeGates.single.complete(const Ok<void>(null));
        _settle(async);

        expect(store.merges.single.single.qty, 2);
        expect(_ready(bloc).isGuest, isFalse);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('flush failure does not merge and does not call get_cart', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..flushResult = const Err(UnexpectedFailure());
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);

        expect(store.merges, isEmpty);
        expect(store.getCartCalls, 0);
        expect(_ready(bloc).isGuest, isTrue);
        expect(_ready(bloc).persistFailed, isTrue);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test(
      'sign-in after a failed guest persist does not merge the stale snapshot',
      () {
        fakeAsync((async) {
          final store = _GuestStore()
            ..items = [const GuestCartItem(variantId: _a, qty: 1)]
            ..listings = [_listing(_a)]
            ..writeResult = const Err(UnexpectedFailure())
            ..mergeCart = [_line(quantity: 2)];
          store.stub(repository, catalog);
          final bloc = buildBloc();
          _loadGuest(bloc, async);

          bloc.add(_add(_a));
          _settle(async);
          expect(_ready(bloc).displayed.single.quantity, 2);
          expect(store.items.single.qty, 1);

          bloc.add(const CartAuthChanged(isAuthenticated: true));
          _settle(async);

          expect(store.merges, isEmpty);
          expect(store.getCartCalls, 0);
          expect(_ready(bloc).isGuest, isTrue);
          expect(_ready(bloc).displayed.single.quantity, 2);
          expect(_ready(bloc).persistFailed, isTrue);

          store.writeResult = const Ok<void>(null);
          bloc.add(const CartRetryRequested());
          _settle(async);

          expect(store.writes.last, [
            const GuestCartItem(variantId: _a, qty: 2),
          ]);
          expect(store.merges.single.single.qty, 2);
          expect(_ready(bloc).isGuest, isFalse);
          unawaited(bloc.close());
          async.flushMicrotasks();
        });
      },
    );

    test(
      'a later guest persist after a failed fold keeps the latest quantity',
      () {
        fakeAsync((async) {
          final store = _GuestStore()
            ..items = [const GuestCartItem(variantId: _a, qty: 1)]
            ..listings = [_listing(_a)]
            ..gateCatalog = true
            ..mergeCart = [_line(quantity: 4)];
          store.stub(repository, catalog);
          final bloc = buildBloc();

          bloc.add(const CartAuthChanged(isAuthenticated: false));
          _settle(async);
          bloc.add(_add(_a));
          _settle(async);

          store.gateCatalog = false;
          store.gateWrites = true;
          store.catalogGate!.complete(Ok([_listing(_a)]));
          _settle(async);
          expect(store.writeGates, hasLength(1));
          expect(_ready(bloc).displayed.single.quantity, 2);

          store.writeGates.single.complete(const Err(UnexpectedFailure()));
          _settle(async);
          expect(_ready(bloc).persistFailed, isTrue);

          store.gateWrites = false;
          store.writeResult = const Ok<void>(null);
          bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 4));
          _settle(async);
          expect(store.items.single.qty, 4);
          expect(_ready(bloc).persistFailed, isFalse);

          bloc.add(const CartAuthChanged(isAuthenticated: true));
          _settle(async);

          expect(store.merges.single.single.qty, 4);
          expect(_ready(bloc).isGuest, isFalse);
          unawaited(bloc.close());
          async.flushMicrotasks();
        });
      },
    );

    test('a stale merge success does not clear guest storage or emit', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..gateMerge = true
          ..mergeCart = [_line(quantity: 1)];
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);
        expect(store.mergeGate, isNotNull);

        bloc.add(const CartResetRequested());
        _settle(async);
        store.mergeGate!.complete(
          Ok(
            GuestCartMergeResult(
              cart: [_line(quantity: 1)],
              adjusted: const [],
              removed: const [],
            ),
          ),
        );
        _settle(async);

        expect(store.clearCalls, 0);
        expect(_ready(bloc).isGuest, isTrue);
        expect(_ready(bloc).displayed.single.quantity, 1);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test(
      'a stale guest persist failure reloads storage and shows persist Retry',
      () {
        fakeAsync((async) {
          final store = _GuestStore()
            ..items = [const GuestCartItem(variantId: _a, qty: 1)]
            ..listings = [_listing(_a)]
            ..gateWrites = true;
          store.stub(repository, catalog);
          final bloc = buildBloc();
          _loadGuest(bloc, async);

          bloc.add(_add(_a));
          _settle(async);
          expect(_ready(bloc).displayed.single.quantity, 2);

          bloc.add(const CartResetRequested());
          _settle(async);
          store.writeGates.single.complete(const Err(UnexpectedFailure()));
          _settle(async);

          final reloaded = _ready(bloc);
          expect(reloaded.isGuest, isTrue);
          expect(reloaded.displayed.single.quantity, 1);
          expect(reloaded.persistFailed, isTrue);
          unawaited(bloc.close());
          async.flushMicrotasks();
        });
      },
    );

    test('merge success clears local storage and merge failure keeps it', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..mergeResult = const Err(NetworkFailure());
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);

        expect(store.clearCalls, 0);
        expect(store.items, isNotEmpty);
        expect(_ready(bloc).mergeFailed, isTrue);
        expect(_ready(bloc).isGuest, isTrue);

        store.mergeResult = null;
        store.mergeCart = [_line(quantity: 1)];
        bloc.add(const CartRetryRequested());
        _settle(async);

        expect(store.merges, hasLength(2));
        expect(store.clearCalls, 1);
        expect(store.items, isEmpty);
        expect(_ready(bloc).mergeFailed, isFalse);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('merge success plus clear failure keeps the remote cart and retries clear only', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..mergeCart = [_line(quantity: 1)]
          ..clearResult = const Err(UnexpectedFailure());
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);

        final failed = _ready(bloc);
        expect(failed.localClearFailed, isTrue);
        expect(failed.mergeFailed, isFalse);
        expect(failed.isGuest, isFalse);
        expect(failed.displayed, [_line(quantity: 1)]);
        expect(store.items, isNotEmpty);
        expect(store.merges, hasLength(1));

        store.clearResult = const Ok<void>(null);
        bloc.add(const CartRetryRequested());
        _settle(async);

        expect(store.merges, hasLength(1));
        expect(store.clearCalls, 2);
        expect(store.getCartCalls, 0);
        expect(_ready(bloc).localClearFailed, isFalse);
        expect(_ready(bloc).displayed, [_line(quantity: 1)]);
        expect(store.items, isEmpty);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test(
      'guest mutations stay blocked while a post-sign-out clear is owed',
      () {
        fakeAsync((async) {
          final store = _GuestStore()
            ..items = [const GuestCartItem(variantId: _a, qty: 1)]
            ..listings = [_listing(_a), _listing(_b)]
            ..mergeCart = [_line(quantity: 1)]
            ..clearResult = const Err(UnexpectedFailure());
          store.stub(repository, catalog);
          final bloc = buildBloc();
          _loadGuest(bloc, async);

          bloc.add(const CartAuthChanged(isAuthenticated: true));
          _settle(async);
          expect(_ready(bloc).localClearFailed, isTrue);

          bloc.add(const CartResetRequested());
          _settle(async);

          final leftover = _ready(bloc);
          expect(leftover.isGuest, isTrue);
          expect(leftover.displayed.single.quantity, 1);
          expect(leftover.persistFailed, isTrue);
          expect(leftover.needsLocalClear, isTrue);
          expect(store.items.single.qty, 1);

          bloc.add(_add(_b));
          bloc.add(const CartQuantitySetRequested(variantId: _a, quantity: 3));
          bloc.add(const CartRemoveRequested(_a));
          _settle(async);

          expect(_ready(bloc).displayed.single.variantId, _a);
          expect(_ready(bloc).displayed.single.quantity, 1);
          expect(_ready(bloc).needsLocalClear, isTrue);
          expect(store.items, [const GuestCartItem(variantId: _a, qty: 1)]);
          expect(store.writes, isEmpty);
          unawaited(bloc.close());
          async.flushMicrotasks();
        });
      },
    );

    test(
      'a failed post-sign-out clear Retry keeps the leftover cart frozen',
      () {
        fakeAsync((async) {
          final store = _GuestStore()
            ..items = [const GuestCartItem(variantId: _a, qty: 1)]
            ..listings = [_listing(_a), _listing(_b)]
            ..mergeCart = [_line(quantity: 1)]
            ..clearResult = const Err(UnexpectedFailure());
          store.stub(repository, catalog);
          final bloc = buildBloc();
          _loadGuest(bloc, async);

          bloc.add(const CartAuthChanged(isAuthenticated: true));
          _settle(async);
          bloc.add(const CartResetRequested());
          _settle(async);
          expect(store.clearCalls, 2);

          bloc.add(const CartRetryRequested());
          _settle(async);

          expect(store.clearCalls, 3);
          expect(store.merges, hasLength(1));
          expect(_ready(bloc).isGuest, isTrue);
          expect(_ready(bloc).displayed.single.quantity, 1);
          expect(_ready(bloc).persistFailed, isTrue);
          expect(_ready(bloc).needsLocalClear, isTrue);
          expect(store.items.single.qty, 1);

          bloc.add(_add(_b));
          _settle(async);
          expect(_ready(bloc).displayed, hasLength(1));
          expect(_ready(bloc).needsLocalClear, isTrue);
          expect(store.items.single.variantId, _a);
          unawaited(bloc.close());
          async.flushMicrotasks();
        });
      },
    );

    test('a successful post-sign-out clear Retry resumes guest mutations', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a), _listing(_b)]
          ..mergeCart = [_line(quantity: 1)]
          ..clearResult = const Err(UnexpectedFailure());
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);
        bloc.add(const CartResetRequested());
        _settle(async);

        bloc.add(_add(_b));
        _settle(async);
        expect(_ready(bloc).displayed.single.variantId, _a);
        expect(_ready(bloc).needsLocalClear, isTrue);

        store.clearResult = const Ok<void>(null);
        bloc.add(const CartRetryRequested());
        _settle(async);

        expect(store.clearCalls, 3);
        expect(store.merges, hasLength(1));
        expect(_ready(bloc).isGuest, isTrue);
        expect(_ready(bloc).displayed, isEmpty);
        expect(_ready(bloc).persistFailed, isFalse);
        expect(_ready(bloc).needsLocalClear, isFalse);
        expect(store.items, isEmpty);

        bloc.add(_add(_b));
        _settle(async);
        expect(_ready(bloc).displayed.single.variantId, _b);
        expect(_ready(bloc).displayed.single.quantity, 1);
        expect(store.items, [const GuestCartItem(variantId: _b, qty: 1)]);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test(
      'sign-out while localClearFailed retries clear before guest reload',
      () {
        fakeAsync((async) {
          final store = _GuestStore()
            ..items = [const GuestCartItem(variantId: _a, qty: 1)]
            ..listings = [_listing(_a)]
            ..mergeCart = [_line(quantity: 1)]
            ..clearResult = const Err(UnexpectedFailure());
          store.stub(repository, catalog);
          final bloc = buildBloc();
          _loadGuest(bloc, async);

          bloc.add(const CartAuthChanged(isAuthenticated: true));
          _settle(async);
          expect(_ready(bloc).localClearFailed, isTrue);

          store.clearResult = const Ok<void>(null);
          bloc.add(const CartResetRequested());
          _settle(async);

          expect(store.clearCalls, 2);
          expect(_ready(bloc).isGuest, isTrue);
          expect(_ready(bloc).displayed, isEmpty);
          expect(store.items, isEmpty);
          unawaited(bloc.close());
          async.flushMicrotasks();
        });
      },
    );

    test('adjusted or removed lines set itemsWereAdjusted', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 4)]
          ..listings = [_listing(_a)]
          ..mergeCart = [_line(quantity: 2)]
          ..mergeAdjusted = const [
            GuestCartMergeAdjustment(variantId: _a, requested: 4, applied: 2),
          ];
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);

        expect(_ready(bloc).itemsWereAdjusted, isTrue);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('a duplicate auth-entry event does not start a second merge', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..gateMerge = true
          ..mergeCart = [_line(quantity: 1)];
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);
        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);

        expect(store.merges, hasLength(1));
        store.mergeGate!.complete(
          Ok(
            GuestCartMergeResult(
              cart: [_line(quantity: 1)],
              adjusted: const [],
              removed: const [],
            ),
          ),
        );
        _settle(async);
        expect(store.merges, hasLength(1));
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('sign-out ignores in-flight work and reloads the guest source', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..gateMerge = true
          ..mergeCart = [_line(quantity: 9)];
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);
        bloc.add(const CartResetRequested());
        _settle(async);

        expect(_ready(bloc).isGuest, isTrue);
        expect(_ready(bloc).displayed.single.quantity, 1);

        store.mergeGate!.complete(
          Ok(
            GuestCartMergeResult(
              cart: [_line(quantity: 9)],
              adjusted: const [],
              removed: const [],
            ),
          ),
        );
        _settle(async);
        expect(_ready(bloc).isGuest, isTrue);
        expect(_ready(bloc).displayed.single.quantity, 1);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('a failed fold persist keeps the held add for a later sign-in', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..gateCatalog = true
          ..mergeCart = [_line(quantity: 2)];
        store.stub(repository, catalog);
        final bloc = buildBloc();

        bloc.add(const CartAuthChanged(isAuthenticated: false));
        _settle(async);
        bloc.add(_add(_a));
        _settle(async);

        store.gateCatalog = false;
        store.gateWrites = true;
        store.catalogGate!.complete(Ok([_listing(_a)]));
        _settle(async);
        expect(store.writeGates, hasLength(1));
        expect(_ready(bloc).displayed.single.quantity, 2);

        store.writeGates.single.complete(const Err(UnexpectedFailure()));
        _settle(async);
        expect(_ready(bloc).persistFailed, isTrue);
        expect(store.items.single.qty, 1);

        store.gateWrites = false;
        store.writeResult = const Ok<void>(null);
        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);

        expect(store.merges.single.single.qty, 2);
        expect(store.items, isEmpty);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('a signed-out auth change during merge does not clear or emit it', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..gateMerge = true
          ..mergeCart = [_line(quantity: 9)];
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);
        expect(store.merges, hasLength(1));
        expect(_ready(bloc).isSyncing, isTrue);

        bloc.add(const CartAuthChanged(isAuthenticated: false));
        _settle(async);
        store.mergeGate!.complete(
          Ok(
            GuestCartMergeResult(
              cart: [_line(quantity: 9)],
              adjusted: const [],
              removed: const [],
            ),
          ),
        );
        _settle(async);

        expect(store.clearCalls, 0);
        expect(store.items.single.qty, 1);
        expect(_ready(bloc).isGuest, isTrue);
        expect(_ready(bloc).isSyncing, isFalse);
        expect(_ready(bloc).displayed.single.quantity, 1);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('a signed-out auth change during clear reloads storage and drops the merge cart', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..mergeCart = [_line(quantity: 9)]
          ..gateClear = true;
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);
        expect(store.clearGate, isNotNull);
        expect(_ready(bloc).isSyncing, isTrue);

        bloc.add(const CartAuthChanged(isAuthenticated: false));
        _settle(async);
        expect(bloc.state, const CartLoading());

        store.clearGate!.complete(const Ok<void>(null));
        _settle(async);

        expect(_ready(bloc).isGuest, isTrue);
        expect(_ready(bloc).isSyncing, isFalse);
        expect(_ready(bloc).displayed, isEmpty);
        expect(store.items, isEmpty);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test(
      'a signed-out auth change during get_cart does not emit the remote cart',
      () {
        fakeAsync((async) {
          final store = _GuestStore()
            ..cartLines = [_line(quantity: 9)]
            ..gateGet = true;
          store.stub(repository, catalog);
          final bloc = buildBloc();
          _loadGuest(bloc, async);

          bloc.add(const CartAuthChanged(isAuthenticated: true));
          _settle(async);
          expect(store.getGate, isNotNull);
          expect(_ready(bloc).isSyncing, isTrue);

          bloc.add(const CartAuthChanged(isAuthenticated: false));
          _settle(async);
          store.getGate!.complete(Ok([_line(quantity: 9)]));
          _settle(async);

          expect(_ready(bloc).isGuest, isTrue);
          expect(_ready(bloc).displayed, isEmpty);
          expect(store.merges, isEmpty);
          unawaited(bloc.close());
          async.flushMicrotasks();
        });
      },
    );

    test('a later signed-out auth change leaves an idle guest cart', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)];
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        store.gateCatalog = true;
        bloc.add(const CartAuthChanged(isAuthenticated: false));
        _settle(async);

        expect(bloc.state, isA<CartReady>());
        expect(_ready(bloc).displayed.single.quantity, 1);
        expect(store.catalogGate, isNull);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('a mutation during local clear is ignored', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..mergeCart = [_line(quantity: 1)]
          ..gateClear = true;
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);
        expect(store.clearGate, isNotNull);
        expect(_ready(bloc).isSyncing, isTrue);

        bloc.add(_add(_b));
        _settle(async);
        expect(store.setCalls, isEmpty);

        store.clearGate!.complete(const Ok<void>(null));
        _settle(async);
        expect(_ready(bloc).isGuest, isFalse);
        expect(_ready(bloc).isSyncing, isFalse);
        expect(_ready(bloc).displayed, [_line(quantity: 1)]);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('CartLoadRequested during auth entry is ignored and merge still completes', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..gateMerge = true
          ..mergeCart = [_line(quantity: 1)]
          ..cartLines = [_line(quantity: 1)];
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);
        expect(store.merges, hasLength(1));

        bloc.add(const CartLoadRequested());
        _settle(async);
        expect(store.getCartCalls, 0);
        store.mergeGate!.complete(
          Ok(
            GuestCartMergeResult(
              cart: [_line(quantity: 9)],
              adjusted: const [],
              removed: const [],
            ),
          ),
        );
        _settle(async);
        expect(store.merges, hasLength(1));
        expect(store.clearCalls, 1);
        expect(_ready(bloc).isGuest, isFalse);
        expect(_ready(bloc).displayed, [_line(quantity: 9)]);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('CartLoadRequested during merge failure is ignored', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..mergeResult = const Err(NetworkFailure())
          ..cartLines = [_line(quantity: 1)];
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);
        expect(_ready(bloc).mergeFailed, isTrue);

        bloc.add(const CartLoadRequested());
        _settle(async);
        expect(store.getCartCalls, 0);
        expect(_ready(bloc).mergeFailed, isTrue);
        expect(_ready(bloc).isGuest, isTrue);
        expect(store.items, isNotEmpty);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test('CartLoadRequested during persist-blocked auth entry is ignored', () {
      fakeAsync((async) {
        final store = _GuestStore()
          ..items = [const GuestCartItem(variantId: _a, qty: 1)]
          ..listings = [_listing(_a)]
          ..flushResult = const Err(UnexpectedFailure())
          ..cartLines = [_line(quantity: 1)];
        store.stub(repository, catalog);
        final bloc = buildBloc();
        _loadGuest(bloc, async);

        bloc.add(const CartAuthChanged(isAuthenticated: true));
        _settle(async);
        expect(_ready(bloc).persistFailed, isTrue);
        expect(_ready(bloc).isSyncing, isTrue);

        bloc.add(const CartLoadRequested());
        _settle(async);
        expect(store.getCartCalls, 0);
        expect(store.merges, isEmpty);
        expect(_ready(bloc).persistFailed, isTrue);
        expect(_ready(bloc).isGuest, isTrue);
        unawaited(bloc.close());
        async.flushMicrotasks();
      });
    });

    test(
      'sign-out during flush, read, catalog, or clear drops the stale result',
      () {
        fakeAsync((async) {
          final store = _GuestStore()
            ..items = [const GuestCartItem(variantId: _a, qty: 1)]
            ..listings = [_listing(_a)]
            ..mergeCart = [_line(quantity: 1)];
          store.stub(repository, catalog);
          final bloc = buildBloc();
          _loadGuest(bloc, async);
          store.gateFlush = true;

          bloc.add(const CartAuthChanged(isAuthenticated: true));
          _settle(async);
          bloc.add(const CartResetRequested());
          _settle(async);
          store.flushGate!.complete(const Ok<void>(null));
          _settle(async);

          expect(store.merges, isEmpty);
          expect(_ready(bloc).isGuest, isTrue);
          unawaited(bloc.close());
          async.flushMicrotasks();
        });
      },
    );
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
    when(repository.flushGuestWrites)
        .thenAnswer((_) async => const Ok<void>(null));
    when(repository.readGuestCart)
        .thenAnswer((_) async => const Ok(<GuestCartItem>[]));
    when(() => repository.writeGuestCart(any()))
        .thenAnswer((_) async => const Ok<void>(null));
    when(repository.clearGuestCart)
        .thenAnswer((_) async => const Ok<void>(null));
    when(() => repository.mergeGuestCart(any())).thenAnswer(
      (_) async =>
          const Ok(GuestCartMergeResult(cart: [], adjusted: [], removed: [])),
    );
  }

  void release() {
    for (final gate in [...gets, ...sets, ...removes]) {
      if (!gate.isCompleted) {
        gate.complete(const Ok(<CartLine>[]));
      }
    }
  }
}

void _loadGuest(CartBloc bloc, FakeAsync async) {
  bloc.add(const CartAuthChanged(isAuthenticated: false));
  _settle(async);
}

ProductVariantListing _listing(String id, {int stock = 8}) {
  return ProductVariantListing(
    id: id,
    productId: _seed.productId,
    productName: _seed.name,
    color: _seed.color,
    storageOrSize: _seed.storageOrSize,
    pricePiasters: _seed.unitPricePiasters,
    stock: stock,
    thumbnailPath: _seed.thumbnailPath,
    imagePaths: const [],
  );
}

final class _GuestStore {
  List<GuestCartItem> items = [];
  List<ProductVariantListing> listings = [];
  List<CartLine> cartLines = const [];
  List<CartLine> mergeCart = const [];
  List<GuestCartMergeAdjustment> mergeAdjusted = const [];
  List<GuestCartMergeRemoval> mergeRemoved = const [];
  Result<void> writeResult = const Ok<void>(null);
  Result<void> flushResult = const Ok<void>(null);
  Result<void> clearResult = const Ok<void>(null);
  Result<GuestCartMergeResult>? mergeResult;
  Result<List<ProductVariantListing>>? catalogResult;

  final List<List<GuestCartItem>> writes = [];
  final List<List<GuestCartItem>> merges = [];
  final List<Completer<Result<void>>> writeGates = [];
  final List<String> setCalls = [];
  Completer<Result<void>>? flushGate;
  Completer<Result<void>>? clearGate;
  Completer<Result<List<CartLine>>>? getGate;
  Completer<Result<GuestCartMergeResult>>? mergeGate;
  Completer<Result<List<ProductVariantListing>>>? catalogGate;

  var gateWrites = false;
  var gateFlush = false;
  var gateMerge = false;
  var gateClear = false;
  var gateGet = false;
  var gateCatalog = false;
  var writerFailed = false;
  var getCartCalls = 0;
  var clearCalls = 0;

  void stub(_MockCartRepository repository, _MockCatalogRepository catalog) {
    when(repository.flushGuestWrites).thenAnswer((_) async {
      for (final gate in writeGates) {
        if (!gate.isCompleted) {
          final result = await gate.future;
          if (result is Err<void>) {
            return result;
          }
        }
      }
      if (clearGate != null && !clearGate!.isCompleted) {
        final result = await clearGate!.future;
        if (result is Err<void>) {
          return result;
        }
      }
      if (gateFlush) {
        flushGate = Completer<Result<void>>();
        gateFlush = false;
        return flushGate!.future;
      }
      if (flushResult is Err<void>) {
        return flushResult;
      }
      if (writerFailed) {
        return const Err(UnexpectedFailure());
      }
      return const Ok<void>(null);
    });
    when(repository.readGuestCart).thenAnswer((_) async {
      return Ok(List<GuestCartItem>.of(items));
    });
    when(() => repository.writeGuestCart(any())).thenAnswer((invocation) async {
      final next = List<GuestCartItem>.of(
        invocation.positionalArguments.first as List<GuestCartItem>,
      );
      writes.add(next);
      if (gateWrites) {
        final gate = Completer<Result<void>>();
        writeGates.add(gate);
        final result = await gate.future;
        if (result is Ok<void>) {
          items = next;
          writerFailed = false;
        } else {
          writerFailed = true;
        }
        return result;
      }
      if (writeResult is Ok<void>) {
        items = next;
        writerFailed = false;
      } else {
        writerFailed = true;
      }
      return writeResult;
    });
    when(repository.clearGuestCart).thenAnswer((_) async {
      clearCalls += 1;
      if (gateClear) {
        clearGate = Completer<Result<void>>();
        gateClear = false;
        final result = await clearGate!.future;
        if (result is Ok<void>) {
          items = [];
          writerFailed = false;
        } else {
          writerFailed = true;
        }
        return result;
      }
      if (clearResult is Ok<void>) {
        items = [];
        writerFailed = false;
      } else {
        writerFailed = true;
      }
      return clearResult;
    });
    when(() => repository.mergeGuestCart(any())).thenAnswer((invocation) async {
      final sent = List<GuestCartItem>.of(
        invocation.positionalArguments.first as List<GuestCartItem>,
      );
      merges.add(sent);
      if (gateMerge) {
        mergeGate = Completer<Result<GuestCartMergeResult>>();
        gateMerge = false;
        return mergeGate!.future;
      }
      return mergeResult ??
          Ok(
            GuestCartMergeResult(
              cart: mergeCart,
              adjusted: mergeAdjusted,
              removed: mergeRemoved,
            ),
          );
    });
    when(repository.getCart).thenAnswer((_) async {
      getCartCalls += 1;
      if (gateGet) {
        getGate = Completer<Result<List<CartLine>>>();
        gateGet = false;
        return getGate!.future;
      }
      return Ok(cartLines);
    });
    when(
      () => repository.setQuantity(
        variantId: any(named: 'variantId'),
        quantity: any(named: 'quantity'),
      ),
    ).thenAnswer((invocation) async {
      final variantId = invocation.namedArguments[#variantId]! as String;
      final quantity = invocation.namedArguments[#quantity]! as int;
      setCalls.add('set $variantId $quantity');
      return Ok(cartLines);
    });
    when(() => catalog.getVariantsByIds(any())).thenAnswer((invocation) async {
      if (gateCatalog) {
        catalogGate = Completer<Result<List<ProductVariantListing>>>();
        return catalogGate!.future;
      }
      if (catalogResult != null) {
        return catalogResult!;
      }
      final ids = invocation.positionalArguments.first as List<String>;
      return Ok([
        for (final listing in listings)
          if (ids.contains(listing.id)) listing,
      ]);
    });
  }
}
