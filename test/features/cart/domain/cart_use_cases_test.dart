import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_merge_result.dart';
import 'package:boson/features/cart/domain/repositories/cart_repository.dart';
import 'package:boson/features/cart/domain/use_cases/cart_use_cases.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const lines = Ok<List<CartLine>>(<CartLine>[]);
  const missing = Err<List<CartLine>>(ServerFailure());

  group('GetCart', () {
    test('forwards the call', () async {
      final repository = _FakeCartRepository(result: lines);

      final actual = await GetCart(repository).call();

      expect(actual, same(lines));
      expect(repository.getCalls, 1);
    });
  });

  group('SetCartQuantity', () {
    test('forwards the variant and quantity', () async {
      final repository = _FakeCartRepository(result: missing);

      final actual = await SetCartQuantity(repository)
          .call(variantId: 'variant-1', quantity: 4);

      expect(actual, same(missing));
      expect(repository.variantId, 'variant-1');
      expect(repository.quantity, 4);
      expect(repository.removeCalls, 0);
    });
  });

  group('RemoveCartItem', () {
    test('forwards the variant', () async {
      final repository = _FakeCartRepository(result: lines);

      final actual = await RemoveCartItem(repository)
          .call(variantId: 'variant-1');

      expect(actual, same(lines));
      expect(repository.variantId, 'variant-1');
      expect(repository.removeCalls, 1);
      expect(repository.quantity, isNull);
    });
  });

  group('ReadGuestCart', () {
    test('forwards the call', () async {
      const items = Ok<List<GuestCartItem>>(<GuestCartItem>[]);
      final repository = _FakeCartRepository(result: lines, guestItems: items);

      final actual = await ReadGuestCart(repository).call();

      expect(actual, same(items));
      expect(repository.readGuestCalls, 1);
    });
  });

  group('WriteGuestCart', () {
    test('forwards the items', () async {
      const written = Ok<void>(null);
      const items = [GuestCartItem(variantId: 'variant-1', qty: 2)];
      final repository = _FakeCartRepository(
        result: lines,
        voidResult: written,
      );

      final actual = await WriteGuestCart(repository).call(items);

      expect(actual, same(written));
      expect(repository.writtenItems, items);
    });
  });

  group('ClearGuestCart', () {
    test('forwards the call', () async {
      const cleared = Ok<void>(null);
      final repository = _FakeCartRepository(
        result: lines,
        voidResult: cleared,
      );

      final actual = await ClearGuestCart(repository).call();

      expect(actual, same(cleared));
      expect(repository.clearCalls, 1);
    });
  });

  group('FlushGuestWrites', () {
    test('forwards the call', () async {
      const flushed = Err<void>(UnexpectedFailure());
      final repository = _FakeCartRepository(
        result: lines,
        voidResult: flushed,
      );

      final actual = await FlushGuestWrites(repository).call();

      expect(actual, same(flushed));
      expect(repository.flushCalls, 1);
    });
  });

  group('MergeGuestCart', () {
    test('forwards the items', () async {
      const merged = Ok(
        GuestCartMergeResult(cart: [], adjusted: [], removed: []),
      );
      const items = [GuestCartItem(variantId: 'variant-1', qty: 2)];
      final repository = _FakeCartRepository(
        result: lines,
        mergeResult: merged,
      );

      final actual = await MergeGuestCart(repository).call(items);

      expect(actual, same(merged));
      expect(repository.mergedItems, items);
    });
  });
}

final class _FakeCartRepository implements CartRepository {
  _FakeCartRepository({
    required this.result,
    this.guestItems = const Ok(<GuestCartItem>[]),
    this.voidResult = const Ok(null),
    this.mergeResult = const Ok(
      GuestCartMergeResult(cart: [], adjusted: [], removed: []),
    ),
  });

  final Result<List<CartLine>> result;
  final Result<List<GuestCartItem>> guestItems;
  final Result<void> voidResult;
  final Result<GuestCartMergeResult> mergeResult;
  int getCalls = 0;
  int removeCalls = 0;
  int readGuestCalls = 0;
  int clearCalls = 0;
  int flushCalls = 0;
  String? variantId;
  int? quantity;
  List<GuestCartItem>? writtenItems;
  List<GuestCartItem>? mergedItems;

  @override
  Future<Result<List<CartLine>>> getCart() {
    getCalls++;
    return Future<Result<List<CartLine>>>.value(result);
  }

  @override
  Future<Result<List<CartLine>>> setQuantity({
    required String variantId,
    required int quantity,
  }) {
    this.variantId = variantId;
    this.quantity = quantity;
    return Future<Result<List<CartLine>>>.value(result);
  }

  @override
  Future<Result<List<CartLine>>> removeItem({required String variantId}) {
    this.variantId = variantId;
    removeCalls++;
    return Future<Result<List<CartLine>>>.value(result);
  }

  @override
  Future<Result<List<GuestCartItem>>> readGuestCart() {
    readGuestCalls++;
    return Future<Result<List<GuestCartItem>>>.value(guestItems);
  }

  @override
  Future<Result<void>> writeGuestCart(List<GuestCartItem> items) {
    writtenItems = items;
    return Future<Result<void>>.value(voidResult);
  }

  @override
  Future<Result<void>> clearGuestCart() {
    clearCalls++;
    return Future<Result<void>>.value(voidResult);
  }

  @override
  Future<Result<void>> flushGuestWrites() {
    flushCalls++;
    return Future<Result<void>>.value(voidResult);
  }

  @override
  Future<Result<GuestCartMergeResult>> mergeGuestCart(
    List<GuestCartItem> items,
  ) {
    mergedItems = items;
    return Future<Result<GuestCartMergeResult>>.value(mergeResult);
  }
}
