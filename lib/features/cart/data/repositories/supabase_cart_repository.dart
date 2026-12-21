import 'package:boson/core/error/failure_mapper.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/cart/data/datasources/cart_remote_data_source.dart';
import 'package:boson/features/cart/data/datasources/guest_cart_local_data_source.dart';
import 'package:boson/features/cart/data/models/cart_rows.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/repositories/cart_repository.dart';

/// Maps cart snapshots and PostgREST errors into [Result].
final class SupabaseCartRepository implements CartRepository {
  /// [dataSource] performs the calls. Parsers run in this class so a bad
  /// snapshot becomes [UnexpectedFailure] at the repository boundary.
  ///
  /// [guestCartLocalDataSource] is retained for Task 3. Guest reads and
  /// writes are not on [CartRepository] yet.
  const SupabaseCartRepository(
    this._dataSource, [
    this.guestCartLocalDataSource,
  ]);

  final CartRemoteDataSource _dataSource;

  /// Local guest cart created during bootstrap. Unused until Task 3.
  final GuestCartLocalDataSource? guestCartLocalDataSource;

  @override
  Future<Result<List<CartLine>>> getCart() {
    return _run(() async {
      final rows = await _dataSource.fetchCart();
      return Ok(_lines(rows));
    });
  }

  @override
  Future<Result<List<CartLine>>> setQuantity({
    required String variantId,
    required int quantity,
  }) {
    return _run(() async {
      final rows = await _dataSource.setQuantity(
        variantId: variantId,
        quantity: quantity,
      );
      return Ok(_lines(rows));
    });
  }

  @override
  Future<Result<List<CartLine>>> removeItem({required String variantId}) {
    return _run(() async {
      final rows = await _dataSource.removeItem(variantId: variantId);
      return Ok(_lines(rows));
    });
  }

  List<CartLine> _lines(List<Map<String, dynamic>> rows) {
    return rows.map(parseCartLine).toList(growable: false);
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
