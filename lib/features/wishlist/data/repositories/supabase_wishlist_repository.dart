import 'package:boson/core/error/failure_mapper.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/wishlist/data/datasources/wishlist_remote_data_source.dart';
import 'package:boson/features/wishlist/data/models/wishlist_rows.dart';
import 'package:boson/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Postgres unique_violation. PostgREST returns this code for a duplicate
/// primary key. [mapException] would otherwise turn it into [ServerFailure].
const _uniqueViolation = '23505';

/// Maps wishlist rows and PostgREST errors into [Result].
final class SupabaseWishlistRepository implements WishlistRepository {
  /// [dataSource] performs the queries. Parsers run in this class so a bad
  /// row becomes [UnexpectedFailure] at the repository boundary.
  const SupabaseWishlistRepository(this._dataSource);

  final WishlistRemoteDataSource _dataSource;

  @override
  Future<Result<List<String>>> getProductIds() {
    return _run(() async {
      final rows = await _dataSource.fetchProductIds();
      return Ok(rows.map(parseWishlistProductId).toList(growable: false));
    });
  }

  @override
  Future<Result<void>> setItem({
    required String productId,
    required bool isWishlisted,
  }) {
    return _run(() async {
      if (isWishlisted) {
        await _insert(productId);
      } else {
        await _dataSource.deleteItem(productId: productId);
      }
      return const Ok(null);
    });
  }

  Future<void> _insert(String productId) async {
    try {
      await _dataSource.insertItem(productId: productId);
    } on PostgrestException catch (error) {
      // A duplicate insert means the product is already saved. Treat that
      // as success so a repeated set does not roll back a filled heart.
      // Match the SQLSTATE exactly. Other 409s, such as 23503, stay failures.
      if (error.code != _uniqueViolation) {
        rethrow;
      }
    }
  }

  Future<Result<T>> _run<T>(Future<Result<T>> Function() action) async {
    try {
      return await action();
    } on Object catch (error) {
      // Programming errors propagate. SDK and transport errors become
      // a Failure. [FormatException] from a parser is [UnexpectedFailure].
      return Err(mapException(error));
    }
  }
}
