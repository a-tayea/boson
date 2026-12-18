import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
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
}

final class _FakeCartRepository implements CartRepository {
  _FakeCartRepository({required this.result});

  final Result<List<CartLine>> result;
  int getCalls = 0;
  int removeCalls = 0;
  String? variantId;
  int? quantity;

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
}
