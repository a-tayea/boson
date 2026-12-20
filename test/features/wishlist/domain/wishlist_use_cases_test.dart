import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:boson/features/wishlist/domain/use_cases/wishlist_use_cases.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ids = Ok<List<String>>(<String>[
    'a2000000-0000-4000-8000-000000000001',
  ]);
  const saved = Ok<void>(null);
  const failed = Err<void>(ServerFailure());

  group('GetWishlistProductIds', () {
    test('forwards the call', () async {
      final repository = _FakeWishlistRepository(idsResult: ids);

      final actual = await GetWishlistProductIds(repository).call();

      expect(actual, same(ids));
      expect(repository.getCalls, 1);
    });
  });

  group('SetWishlistItem', () {
    test('forwards the product and desired membership', () async {
      final repository = _FakeWishlistRepository(setResult: saved);

      final actual = await SetWishlistItem(repository).call(
        productId: 'a2000000-0000-4000-8000-000000000001',
        isWishlisted: true,
      );

      expect(actual, same(saved));
      expect(repository.productId, 'a2000000-0000-4000-8000-000000000001');
      expect(repository.isWishlisted, isTrue);
      expect(repository.setCalls, 1);
    });

    test('forwards a repository failure', () async {
      final repository = _FakeWishlistRepository(setResult: failed);

      final actual = await SetWishlistItem(repository).call(
        productId: 'a2000000-0000-4000-8000-000000000002',
        isWishlisted: false,
      );

      expect(actual, same(failed));
      expect(repository.productId, 'a2000000-0000-4000-8000-000000000002');
      expect(repository.isWishlisted, isFalse);
    });
  });
}

final class _FakeWishlistRepository implements WishlistRepository {
  _FakeWishlistRepository({
    this.idsResult = const Ok(<String>[]),
    this.setResult = const Ok(null),
  });

  final Result<List<String>> idsResult;
  final Result<void> setResult;
  int getCalls = 0;
  int setCalls = 0;
  String? productId;
  bool? isWishlisted;

  @override
  Future<Result<List<String>>> getProductIds() {
    getCalls++;
    return Future<Result<List<String>>>.value(idsResult);
  }

  @override
  Future<Result<void>> setItem({
    required String productId,
    required bool isWishlisted,
  }) {
    setCalls++;
    this.productId = productId;
    this.isWishlisted = isWishlisted;
    return Future<Result<void>>.value(setResult);
  }
}
