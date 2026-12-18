import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/failure_mapper.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/orders/data/datasources/order_remote_data_source.dart';
import 'package:boson/features/orders/data/models/order_rows.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:boson/features/orders/domain/order_id.dart';
import 'package:boson/features/orders/domain/repositories/order_repository.dart';

/// Maps order rows and PostgREST errors into [Result].
final class SupabaseOrderRepository implements OrderRepository {
  /// [dataSource] performs the calls. Parsers run in this class so a bad
  /// payload becomes [UnexpectedFailure] at the repository boundary.
  const SupabaseOrderRepository(this._dataSource);

  final OrderRemoteDataSource _dataSource;

  @override
  Future<Result<CartTotal>> getCartTotal() {
    return _run(() async {
      final row = await _dataSource.fetchCartTotal();
      return Ok(parseCartTotal(row));
    });
  }

  @override
  Future<Result<String>> placeOrder({
    required int expectedTotalPiasters,
    required String idempotencyKey,
  }) {
    return _run(() async {
      final id = await _dataSource.placeOrder(
        expectedTotalPiasters: expectedTotalPiasters,
        idempotencyKey: idempotencyKey,
      );
      return Ok(id);
    });
  }

  @override
  Future<Result<Order>> getOrderDetails(String id) {
    final trimmed = id.trim();
    // An invalid uuid is `22P02` from Postgres, and that becomes
    // [ServerFailure]. A route id that is not a uuid is not found.
    if (!isOrderId(trimmed)) {
      return Future<Result<Order>>.value(const Err(NotFoundFailure()));
    }
    return _run(() async {
      final row = await _dataSource.fetchOrderDetails(trimmed);
      if (row == null) {
        return const Err(NotFoundFailure());
      }
      return Ok(parseOrder(row));
    });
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
