import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:boson/features/wishlist/domain/use_cases/wishlist_use_cases.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_bloc.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_event.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_state.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockWishlistRepository extends Mock implements WishlistRepository {}

class _MockCatalogRepository extends Mock implements CatalogRepository {}

const _a = 'a2000000-0000-4000-8000-000000000001';
const _b = 'a2000000-0000-4000-8000-000000000002';
const _c = 'a2000000-0000-4000-8000-000000000003';

void main() {
  late _MockWishlistRepository wishlistRepository;
  late _MockCatalogRepository catalogRepository;

  setUp(() {
    wishlistRepository = _MockWishlistRepository();
    catalogRepository = _MockCatalogRepository();
  });

  WishlistBloc buildBloc() {
    return WishlistBloc(
      getWishlistProductIds: GetWishlistProductIds(wishlistRepository),
      setWishlistItem: SetWishlistItem(wishlistRepository),
      getListingsByIds: GetListingsByIds(catalogRepository),
    );
  }

  group('load', () {
    test('a successful load fills the id set and leaves the list idle', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();

        bloc.add(const WishlistLoadRequested());
        _settle(async);
        expect(bloc.state, const WishlistLoading());

        gates.ids.single.complete(const Ok([_b, _a]));
        _settle(async);

        final ready = _ready(bloc);
        expect(ready.wishlistedIds, {_a, _b});
        expect(ready.orderedIds, [_b, _a]);
        expect(ready.displayedProducts, isEmpty);
        expect(ready.listStatus, WishlistListStatus.idle);
        _finish(bloc, async, gates);
      });
    });

    test('a set during the first load is held and applied after success', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();

        bloc.add(const WishlistLoadRequested());
        _settle(async);
        bloc.add(const WishlistSetRequested(productId: _a, isWishlisted: true));
        _settle(async);

        expect(bloc.state, const WishlistLoading());
        expect(gates.sets, isEmpty);

        gates.ids.single.complete(const Ok(<String>[]));
        _settle(async);

        expect(_ready(bloc).wishlistedIds, {_a});
        expect(_ready(bloc).orderedIds, [_a]);
        expect(gates.calls, ['set $_a true']);
        gates.sets.single.complete(const Ok(null));
        _settle(async);
        expect(_ready(bloc).wishlistedIds, {_a});
        _finish(bloc, async, gates);
      });
    });

    test('a failed first load drops a held set and stays retryable', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();

        bloc.add(const WishlistLoadRequested());
        _settle(async);
        bloc.add(const WishlistSetRequested(productId: _a, isWishlisted: true));
        _settle(async);
        gates.ids.single.complete(const Err(NetworkFailure()));
        _settle(async);

        expect(
          bloc.state,
          const WishlistLoadFailure(NetworkFailure(), errorId: 1),
        );
        expect(gates.sets, isEmpty);

        bloc.add(const WishlistSetRequested(productId: _a, isWishlisted: true));
        _settle(async);
        expect(gates.ids, hasLength(2));
        gates.ids.last.complete(const Ok(<String>[]));
        _settle(async);

        expect(_ready(bloc).wishlistedIds, {_a});
        expect(gates.calls, ['set $_a true']);
        gates.sets.single.complete(const Ok(null));
        _settle(async);
        _finish(bloc, async, gates);
      });
    });

    test('a failed load retry increments the load error id', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();

        bloc.add(const WishlistLoadRequested());
        _settle(async);
        gates.ids.single.complete(const Err(NetworkFailure()));
        _settle(async);
        expect(
          bloc.state,
          const WishlistLoadFailure(NetworkFailure(), errorId: 1),
        );

        bloc.add(const WishlistSetRequested(productId: _a, isWishlisted: true));
        _settle(async);
        expect(gates.ids, hasLength(2));
        gates.ids.last.complete(const Err(NetworkFailure()));
        _settle(async);

        expect(
          bloc.state,
          const WishlistLoadFailure(NetworkFailure(), errorId: 2),
        );
        expect(gates.sets, isEmpty);
        _finish(bloc, async, gates);
      });
    });

    test('list retry after a failed load restores ids and listings', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();

        bloc.add(const WishlistLoadRequested());
        _settle(async);
        gates.ids.single.complete(const Err(NetworkFailure()));
        _settle(async);

        bloc.add(const WishlistListRequested());
        _settle(async);
        expect(bloc.state, const WishlistLoading());
        gates.ids.last.complete(const Ok([_a]));
        _settle(async);
        gates.ids.last.complete(const Ok([_a]));
        _settle(async);
        gates.listings.last.complete(Ok([_listing(_a)]));
        _settle(async);

        final ready = _ready(bloc);
        expect(ready.wishlistedIds, {_a});
        expect(ready.displayedProducts, [_listing(_a)]);
        expect(ready.listStatus, WishlistListStatus.ready);
        _finish(bloc, async, gates);
      });
    });
  });

  group('optimistic success', () {
    test('an add fills the heart before the write returns', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();
        _load(bloc, async, gates, const []);

        bloc.add(const WishlistSetRequested(productId: _a, isWishlisted: true));
        _settle(async);

        expect(_ready(bloc).wishlistedIds, {_a});
        expect(_ready(bloc).orderedIds, [_a]);
        expect(gates.calls, ['set $_a true']);

        gates.sets.single.complete(const Ok(null));
        _settle(async);
        expect(_ready(bloc).wishlistedIds, {_a});
        expect(_ready(bloc).mutationFailure, isNull);
        _finish(bloc, async, gates);
      });
    });
  });

  group('list sync', () {
    test('list load keeps created_at order and omits missing listings', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();
        _load(bloc, async, gates, [_b, _a, _c]);

        bloc.add(const WishlistListRequested());
        _settle(async);
        gates.ids.last.complete(const Ok([_b, _a, _c]));
        _settle(async);
        gates.listings.last.complete(Ok([_listing(_a), _listing(_b)]));
        _settle(async);

        final ready = _ready(bloc);
        expect(ready.orderedIds, [_b, _a, _c]);
        expect(ready.displayedProducts, [_listing(_b), _listing(_a)]);
        expect(ready.wishlistedIds, {_a, _b, _c});
        _finish(bloc, async, gates);
      });
    });

    test('a list error keeps ids so hearts stay correct', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();
        _load(bloc, async, gates, [_a]);

        bloc.add(const WishlistListRequested());
        _settle(async);
        gates.ids.last.complete(const Ok([_a]));
        _settle(async);
        gates.listings.last.complete(const Err(NetworkFailure()));
        _settle(async);

        final ready = _ready(bloc);
        expect(ready.wishlistedIds, {_a});
        expect(ready.orderedIds, [_a]);
        expect(ready.listStatus, WishlistListStatus.failure);
        expect(ready.listFailure, const NetworkFailure());
        _finish(bloc, async, gates);
      });
    });

    test('an add prepends ordered ids and displayed products', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();
        _loadList(bloc, async, gates, [_b], [_listing(_b)]);

        bloc.add(const WishlistSetRequested(productId: _a, isWishlisted: true));
        _settle(async);

        expect(_ready(bloc).orderedIds, [_a, _b]);
        expect(_ready(bloc).wishlistedIds, {_a, _b});
        expect(gates.listingCalls.last, [_a]);

        gates.listings.last.complete(Ok([_listing(_a)]));
        _settle(async);
        expect(_ready(bloc).displayedProducts, [_listing(_a), _listing(_b)]);

        gates.sets.single.complete(const Ok(null));
        _settle(async);
        _finish(bloc, async, gates);
      });
    });

    test('a remove drops the product immediately', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();
        _loadList(bloc, async, gates, [_a, _b], [_listing(_a), _listing(_b)]);

        bloc.add(
          const WishlistSetRequested(productId: _a, isWishlisted: false),
        );
        _settle(async);

        final ready = _ready(bloc);
        expect(ready.wishlistedIds, {_b});
        expect(ready.orderedIds, [_b]);
        expect(ready.displayedProducts, [_listing(_b)]);
        gates.sets.single.complete(const Ok(null));
        _settle(async);
        _finish(bloc, async, gates);
      });
    });

    test('removing the last visible product emits empty immediately', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();
        _loadList(bloc, async, gates, [_a], [_listing(_a)]);

        bloc.add(
          const WishlistSetRequested(productId: _a, isWishlisted: false),
        );
        _settle(async);

        final ready = _ready(bloc);
        expect(ready.wishlistedIds, isEmpty);
        expect(ready.orderedIds, isEmpty);
        expect(ready.displayedProducts, isEmpty);
        expect(ready.listStatus, WishlistListStatus.ready);
        gates.sets.single.complete(const Ok(null));
        _settle(async);
        _finish(bloc, async, gates);
      });
    });
  });

  group('mutation failure', () {
    test('failure rolls back only that product', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();
        _load(bloc, async, gates, [_b]);

        bloc.add(const WishlistSetRequested(productId: _a, isWishlisted: true));
        _settle(async);
        bloc.add(
          const WishlistSetRequested(productId: _b, isWishlisted: false),
        );
        _settle(async);

        expect(_ready(bloc).wishlistedIds, {_a});
        gates.sets[0].complete(const Err(NetworkFailure()));
        _settle(async);

        final afterFirst = _ready(bloc);
        expect(afterFirst.wishlistedIds, isEmpty);
        expect(afterFirst.mutationFailure, const NetworkFailure());
        expect(afterFirst.mutationErrorId, 1);

        gates.sets[1].complete(const Ok(null));
        _settle(async);
        expect(_ready(bloc).wishlistedIds, isEmpty);
        _finish(bloc, async, gates);
      });
    });

    test('a failed latest remove restores that card', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();
        _loadList(bloc, async, gates, [_a], [_listing(_a)]);

        bloc.add(
          const WishlistSetRequested(productId: _a, isWishlisted: false),
        );
        _settle(async);
        expect(_ready(bloc).displayedProducts, isEmpty);

        gates.sets.single.complete(const Err(ServerFailure()));
        _settle(async);

        final ready = _ready(bloc);
        expect(ready.wishlistedIds, {_a});
        expect(ready.orderedIds, [_a]);
        expect(ready.displayedProducts, [_listing(_a)]);
        expect(ready.mutationFailure, const ServerFailure());
        _finish(bloc, async, gates);
      });
    });
  });

  group('latest wins', () {
    test('rapid taps on the same product settle on the last desired value', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();
        _load(bloc, async, gates, const []);

        bloc.add(const WishlistSetRequested(productId: _a, isWishlisted: true));
        _settle(async);
        bloc.add(
          const WishlistSetRequested(productId: _a, isWishlisted: false),
        );
        _settle(async);
        bloc.add(const WishlistSetRequested(productId: _a, isWishlisted: true));
        _settle(async);

        expect(_ready(bloc).wishlistedIds, {_a});
        expect(gates.calls, ['set $_a true']);

        gates.sets.single.complete(const Ok(null));
        _settle(async);
        expect(_ready(bloc).wishlistedIds, {_a});
        expect(gates.calls, ['set $_a true']);
        _finish(bloc, async, gates);
      });
    });

    test('taps on different products run in parallel', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();
        _load(bloc, async, gates, const []);

        bloc.add(const WishlistSetRequested(productId: _a, isWishlisted: true));
        bloc.add(const WishlistSetRequested(productId: _b, isWishlisted: true));
        _settle(async);

        expect(gates.calls, ['set $_a true', 'set $_b true']);
        expect(_ready(bloc).wishlistedIds, {_a, _b});

        gates.sets[1].complete(const Ok(null));
        _settle(async);
        expect(_ready(bloc).wishlistedIds, {_a, _b});
        gates.sets[0].complete(const Ok(null));
        _settle(async);
        _finish(bloc, async, gates);
      });
    });

    test(
      'stale success updates confirmed, keeps the newer UI, and sends desired',
      () {
        fakeAsync((async) {
          final gates = _Gates()..stub(wishlistRepository, catalogRepository);
          final bloc = buildBloc();
          _load(bloc, async, gates, const []);

          bloc.add(
            const WishlistSetRequested(productId: _a, isWishlisted: true),
          );
          _settle(async);
          bloc.add(
            const WishlistSetRequested(productId: _a, isWishlisted: false),
          );
          _settle(async);

          expect(_ready(bloc).wishlistedIds, isEmpty);
          expect(gates.calls, ['set $_a true']);

          gates.sets.single.complete(const Ok(null));
          _settle(async);

          expect(_ready(bloc).wishlistedIds, isEmpty);
          expect(gates.calls, ['set $_a true', 'set $_a false']);

          gates.sets.last.complete(const Ok(null));
          _settle(async);
          expect(_ready(bloc).wishlistedIds, isEmpty);
          expect(_ready(bloc).mutationFailure, isNull);
          _finish(bloc, async, gates);
        });
      },
    );

    test('add-then-remove stale success sends the delete after the insert', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();
        _loadList(bloc, async, gates, const [], const []);

        bloc.add(const WishlistSetRequested(productId: _a, isWishlisted: true));
        _settle(async);
        gates.listings.last.complete(Ok([_listing(_a)]));
        _settle(async);
        expect(_ready(bloc).displayedProducts, [_listing(_a)]);

        bloc.add(
          const WishlistSetRequested(productId: _a, isWishlisted: false),
        );
        _settle(async);
        expect(_ready(bloc).wishlistedIds, isEmpty);
        expect(_ready(bloc).displayedProducts, isEmpty);

        gates.sets.single.complete(const Ok(null));
        _settle(async);

        expect(_ready(bloc).wishlistedIds, isEmpty);
        expect(_ready(bloc).displayedProducts, isEmpty);
        expect(gates.calls, ['set $_a true', 'set $_a false']);

        gates.sets.last.complete(const Ok(null));
        _settle(async);
        expect(_ready(bloc).wishlistedIds, isEmpty);
        _finish(bloc, async, gates);
      });
    });

    test('add-then-remove stale failure sends no delete', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();
        _load(bloc, async, gates, const []);

        bloc.add(const WishlistSetRequested(productId: _a, isWishlisted: true));
        _settle(async);
        bloc.add(
          const WishlistSetRequested(productId: _a, isWishlisted: false),
        );
        _settle(async);

        gates.sets.single.complete(const Err(NetworkFailure()));
        _settle(async);

        expect(_ready(bloc).wishlistedIds, isEmpty);
        expect(_ready(bloc).mutationFailure, isNull);
        expect(gates.calls, ['set $_a true']);
        _finish(bloc, async, gates);
      });
    });

    test(
      'stale failure leaves confirmed unchanged and proceeds with desired',
      () {
        fakeAsync((async) {
          final gates = _Gates()..stub(wishlistRepository, catalogRepository);
          final bloc = buildBloc();
          _load(bloc, async, gates, [_a]);

          bloc.add(
            const WishlistSetRequested(productId: _a, isWishlisted: false),
          );
          _settle(async);
          bloc.add(
            const WishlistSetRequested(productId: _a, isWishlisted: true),
          );
          _settle(async);

          expect(_ready(bloc).wishlistedIds, {_a});
          gates.sets.single.complete(const Err(NetworkFailure()));
          _settle(async);

          expect(_ready(bloc).wishlistedIds, {_a});
          expect(_ready(bloc).mutationFailure, isNull);
          expect(gates.calls, ['set $_a false']);
          _finish(bloc, async, gates);
        });
      },
    );
  });

  group('sign-out and stale responses', () {
    test('reset drops a late write and returns to initial', () {
      fakeAsync((async) {
        final gates = _Gates()..stub(wishlistRepository, catalogRepository);
        final bloc = buildBloc();
        _load(bloc, async, gates, const []);

        bloc.add(const WishlistSetRequested(productId: _a, isWishlisted: true));
        _settle(async);
        bloc.add(const WishlistResetRequested());
        _settle(async);

        expect(bloc.state, const WishlistInitial());
        gates.sets.single.complete(const Ok(null));
        _settle(async);
        expect(bloc.state, const WishlistInitial());

        bloc.add(const WishlistLoadRequested());
        _settle(async);
        gates.ids.last.complete(const Ok([_b]));
        _settle(async);
        expect(_ready(bloc).wishlistedIds, {_b});
        _finish(bloc, async, gates);
      });
    });

    test(
      'a load response from before reset does not fill the next session',
      () {
        fakeAsync((async) {
          final gates = _Gates()..stub(wishlistRepository, catalogRepository);
          final bloc = buildBloc();

          bloc.add(const WishlistLoadRequested());
          _settle(async);
          bloc.add(const WishlistResetRequested());
          _settle(async);
          gates.ids.single.complete(const Ok([_a]));
          _settle(async);

          expect(bloc.state, const WishlistInitial());
          _finish(bloc, async, gates);
        });
      },
    );
  });
}

ProductListing _listing(String id) {
  return ProductListing(
    id: id,
    categoryId: 'a1000000-0000-4000-8000-000000000001',
    name: 'Phone $id',
    description: null,
    createdAt: DateTime.utc(2026, 6, 17),
    rating: const ProductRating(average: null, count: 0),
    minPricePiasters: 1000,
    inStock: true,
    thumbnailPath: null,
  );
}

WishlistReady _ready(WishlistBloc bloc) => bloc.state as WishlistReady;

void _load(WishlistBloc bloc, FakeAsync async, _Gates gates, List<String> ids) {
  bloc.add(const WishlistLoadRequested());
  _settle(async);
  gates.ids.last.complete(Ok(ids));
  _settle(async);
}

void _loadList(
  WishlistBloc bloc,
  FakeAsync async,
  _Gates gates,
  List<String> ids,
  List<ProductListing> listings,
) {
  _load(bloc, async, gates, ids);
  bloc.add(const WishlistListRequested());
  _settle(async);
  gates.ids.last.complete(Ok(ids));
  _settle(async);
  gates.listings.last.complete(Ok(listings));
  _settle(async);
}

void _settle(FakeAsync async) {
  async.flushMicrotasks();
  async.elapse(const Duration(milliseconds: 1));
  async.flushMicrotasks();
}

void _finish(WishlistBloc bloc, FakeAsync async, _Gates gates) {
  for (var pass = 0; pass < 8; pass++) {
    gates.release();
    async.flushMicrotasks();
  }
  unawaited(bloc.close());
  async.flushMicrotasks();
}

final class _Gates {
  final List<Completer<Result<List<String>>>> ids = [];
  final List<Completer<Result<void>>> sets = [];
  final List<Completer<Result<List<ProductListing>>>> listings = [];
  final List<String> calls = [];
  final List<List<String>> listingCalls = [];

  void stub(
    _MockWishlistRepository wishlistRepository,
    _MockCatalogRepository catalogRepository,
  ) {
    when(wishlistRepository.getProductIds).thenAnswer((_) {
      final gate = Completer<Result<List<String>>>();
      ids.add(gate);
      return gate.future;
    });
    when(
      () => wishlistRepository.setItem(
        productId: any(named: 'productId'),
        isWishlisted: any(named: 'isWishlisted'),
      ),
    ).thenAnswer((invocation) {
      final productId = invocation.namedArguments[#productId]! as String;
      final isWishlisted = invocation.namedArguments[#isWishlisted]! as bool;
      calls.add('set $productId $isWishlisted');
      final gate = Completer<Result<void>>();
      sets.add(gate);
      return gate.future;
    });
    when(() => catalogRepository.getListingsByIds(any()))
        .thenAnswer((invocation) {
          final requested = List<String>.of(
            invocation.positionalArguments.first! as List<String>,
          );
          listingCalls.add(requested);
          final gate = Completer<Result<List<ProductListing>>>();
          listings.add(gate);
          return gate.future;
        });
  }

  void release() {
    for (final gate in ids) {
      if (!gate.isCompleted) {
        gate.complete(const Ok(<String>[]));
      }
    }
    for (final gate in sets) {
      if (!gate.isCompleted) {
        gate.complete(const Ok(null));
      }
    }
    for (final gate in listings) {
      if (!gate.isCompleted) {
        gate.complete(const Ok(<ProductListing>[]));
      }
    }
  }
}
