import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/failure_mapper.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/cart/data/datasources/cart_remote_data_source.dart';
import 'package:boson/features/cart/data/datasources/guest_cart_local_data_source.dart';
import 'package:boson/features/cart/data/models/cart_rows.dart';
import 'package:boson/features/cart/data/models/guest_cart_rows.dart';
import 'package:boson/features/cart/data/models/merge_guest_cart_rows.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_merge_result.dart';
import 'package:boson/features/cart/domain/repositories/cart_repository.dart';

/// Maps cart snapshots, guest storage, and PostgREST errors into [Result].
final class SupabaseCartRepository implements CartRepository {
  /// [dataSource] performs the remote calls. [guestCartLocalDataSource] is
  /// the Task 1 guest source. Parsers run in this class so a bad snapshot
  /// becomes [UnexpectedFailure] at the repository boundary.
  const SupabaseCartRepository(
    this._dataSource,
    this._guestCartLocalDataSource,
  );

  final CartRemoteDataSource _dataSource;
  final GuestCartLocalDataSource _guestCartLocalDataSource;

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

  @override
  Future<Result<List<GuestCartItem>>> readGuestCart() {
    // Local read waits for the writer tail, then returns the last
    // successful snapshot. It does not report a leftover persist error.
    return _run(() async {
      final items = await _guestCartLocalDataSource.readGuestCart();
      return Ok(items);
    });
  }

  @override
  Future<Result<void>> writeGuestCart(List<GuestCartItem> items) {
    final invalid = _guestWriteFailure(items);
    if (invalid != null) {
      return Future<Result<void>>.value(Err(invalid));
    }
    return _run(() async {
      await _guestCartLocalDataSource.writeGuestCart(items);
      return const Ok(null);
    });
  }

  @override
  Future<Result<void>> clearGuestCart() {
    return _run(() async {
      await _guestCartLocalDataSource.clearGuestCart();
      return const Ok(null);
    });
  }

  @override
  Future<Result<void>> flushGuestWrites() {
    return _run(() async {
      await _guestCartLocalDataSource.flushGuestWrites();
      return const Ok(null);
    });
  }

  @override
  Future<Result<GuestCartMergeResult>> mergeGuestCart(
    List<GuestCartItem> items,
  ) {
    return _run(() async {
      final payload = await _dataSource.mergeGuestCart([
        for (final item in items)
          <String, dynamic>{'variant_id': item.variantId, 'qty': item.qty},
      ]);
      return Ok(_mergeResult(payload));
    });
  }

  List<CartLine> _lines(List<Map<String, dynamic>> rows) {
    return rows.map(parseCartLine).toList(growable: false);
  }

  GuestCartMergeResult _mergeResult(Map<String, dynamic> payload) {
    final cart = payload['cart'];
    final adjusted = payload['adjusted'];
    final removed = payload['removed'];
    if (cart is! List || adjusted is! List || removed is! List) {
      throw const FormatException('merge');
    }
    return GuestCartMergeResult(
      cart: [for (final row in cart) parseCartLine(_asRow(row, 'cart'))],
      adjusted: [
        for (final row in adjusted)
          parseGuestCartMergeAdjustment(_asRow(row, 'adjusted')),
      ],
      removed: [
        for (final row in removed)
          parseGuestCartMergeRemoval(_asRow(row, 'removed')),
      ],
    );
  }

  Map<String, dynamic> _asRow(Object? value, String field) {
    if (value is! Map<String, dynamic>) {
      throw FormatException(field);
    }
    return value;
  }

  Failure? _guestWriteFailure(List<GuestCartItem> items) {
    final ids = <String>{};
    for (final item in items) {
      if (!isGuestCartVariantId(item.variantId) ||
          item.qty < 1 ||
          item.qty > 10) {
        return const ValidationFailure();
      }
      ids.add(item.variantId);
    }
    if (ids.length > guestCartDistinctLineCap) {
      return const ValidationFailure();
    }
    return null;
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
