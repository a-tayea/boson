import 'dart:io';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/wishlist/data/datasources/wishlist_remote_data_source.dart';
import 'package:boson/features/wishlist/data/repositories/supabase_wishlist_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _firstProductId = 'a2000000-0000-4000-8000-000000000001';
const _secondProductId = 'a2000000-0000-4000-8000-000000000002';

void main() {
  late _FakeWishlistRemoteDataSource source;
  late SupabaseWishlistRepository repository;

  setUp(() {
    source = _FakeWishlistRemoteDataSource();
    repository = SupabaseWishlistRepository(source);
  });

  group('getProductIds', () {
    test('returns ids in source order', () async {
      source.rows = [
        {'product_id': _secondProductId},
        {'product_id': _firstProductId},
      ];

      final result = await repository.getProductIds();

      expect(result, isA<Ok<List<String>>>());
      expect((result as Ok<List<String>>).value, [
        _secondProductId,
        _firstProductId,
      ]);
    });

    test('an empty wishlist is an empty list', () async {
      final result = await repository.getProductIds();

      expect(result, isA<Ok<List<String>>>());
      expect((result as Ok<List<String>>).value, isEmpty);
    });

    test('maps a socket exception to a network failure', () async {
      source.error = const SocketException('failed');

      final result = await repository.getProductIds();

      expect(result, isA<Err<List<String>>>());
      expect((result as Err<List<String>>).failure, isA<NetworkFailure>());
    });

    test('maps a postgrest exception to a server failure', () async {
      source.error = const PostgrestException(message: 'db error', code: '500');

      final result = await repository.getProductIds();

      expect(result, isA<Err<List<String>>>());
      expect((result as Err<List<String>>).failure, isA<ServerFailure>());
    });

    test('maps an auth exception to an auth failure', () async {
      source.error = const AuthException('missing session');

      final result = await repository.getProductIds();

      expect(result, isA<Err<List<String>>>());
      expect((result as Err<List<String>>).failure, isA<AuthFailure>());
    });

    test('maps a malformed id row to an unexpected failure', () async {
      source.rows = [
        {'product_id': 'not-a-uuid'},
      ];

      final result = await repository.getProductIds();

      expect(result, isA<Err<List<String>>>());
      expect((result as Err<List<String>>).failure, isA<UnexpectedFailure>());
    });

    test('maps a missing product id to an unexpected failure', () async {
      source.rows = [<String, dynamic>{}];

      final result = await repository.getProductIds();

      expect(result, isA<Err<List<String>>>());
      expect((result as Err<List<String>>).failure, isA<UnexpectedFailure>());
    });

    test('programming errors propagate', () {
      source.error = ArgumentError('bug');

      expect(repository.getProductIds(), throwsArgumentError);
    });
  });

  group('setItem', () {
    test('inserts when the product should be wishlisted', () async {
      final result = await repository.setItem(
        productId: _firstProductId,
        isWishlisted: true,
      );

      expect(result, isA<Ok<void>>());
      expect(source.insertedProductId, _firstProductId);
      expect(source.insertCalls, 1);
      expect(source.deleteCalls, 0);
    });

    test('deletes when the product should not be wishlisted', () async {
      final result = await repository.setItem(
        productId: _firstProductId,
        isWishlisted: false,
      );

      expect(result, isA<Ok<void>>());
      expect(source.deletedProductId, _firstProductId);
      expect(source.deleteCalls, 1);
      expect(source.insertCalls, 0);
    });

    test('a duplicate insert succeeds', () async {
      source.error = const PostgrestException(
        message: 'duplicate key value violates unique constraint',
        code: '23505',
      );

      final result = await repository.setItem(
        productId: _firstProductId,
        isWishlisted: true,
      );

      expect(result, isA<Ok<void>>());
      expect(source.insertCalls, 1);
    });

    test('a duplicate delete code is still a server failure', () async {
      source.error = const PostgrestException(
        message: 'duplicate key value violates unique constraint',
        code: '23505',
      );

      final result = await repository.setItem(
        productId: _firstProductId,
        isWishlisted: false,
      );

      expect(result, isA<Err<void>>());
      expect((result as Err<void>).failure, isA<ServerFailure>());
    });

    test('a foreign key violation stays a server failure', () async {
      source.error = const PostgrestException(
        message: 'insert or update on table violates foreign key constraint',
        code: '23503',
      );

      final result = await repository.setItem(
        productId: _firstProductId,
        isWishlisted: true,
      );

      expect(result, isA<Err<void>>());
      expect((result as Err<void>).failure, isA<ServerFailure>());
    });

    test('delete of a missing row succeeds', () async {
      final result = await repository.setItem(
        productId: _secondProductId,
        isWishlisted: false,
      );

      expect(result, isA<Ok<void>>());
      expect(source.deletedProductId, _secondProductId);
      expect(source.deleteCalls, 1);
    });

    test('maps a socket exception to a network failure', () async {
      source.error = const SocketException('failed');

      final result = await repository.setItem(
        productId: _firstProductId,
        isWishlisted: true,
      );

      expect(result, isA<Err<void>>());
      expect((result as Err<void>).failure, isA<NetworkFailure>());
    });

    test('maps a postgrest exception to a server failure', () async {
      source.error = const PostgrestException(message: 'db error', code: '500');

      final result = await repository.setItem(
        productId: _firstProductId,
        isWishlisted: true,
      );

      expect(result, isA<Err<void>>());
      expect((result as Err<void>).failure, isA<ServerFailure>());
    });

    test('maps an inactive product insert to a server failure', () async {
      source.error = const PostgrestException(
        message: 'new row violates row-level security policy',
        code: '42501',
      );

      final result = await repository.setItem(
        productId: _firstProductId,
        isWishlisted: true,
      );

      expect(result, isA<Err<void>>());
      expect((result as Err<void>).failure, isA<ServerFailure>());
    });

    test('maps an auth exception to an auth failure', () async {
      source.error = const AuthException('missing session');

      final result = await repository.setItem(
        productId: _firstProductId,
        isWishlisted: true,
      );

      expect(result, isA<Err<void>>());
      expect((result as Err<void>).failure, isA<AuthFailure>());
    });

    test('maps a delete auth exception to an auth failure', () async {
      source.error = const AuthException('missing session');

      final result = await repository.setItem(
        productId: _firstProductId,
        isWishlisted: false,
      );

      expect(result, isA<Err<void>>());
      expect((result as Err<void>).failure, isA<AuthFailure>());
      expect(source.deleteCalls, 1);
      expect(source.insertCalls, 0);
    });

    test('programming errors propagate', () {
      source.error = ArgumentError('bug');

      expect(
        repository.setItem(productId: _firstProductId, isWishlisted: true),
        throwsArgumentError,
      );
    });
  });
}

final class _FakeWishlistRemoteDataSource implements WishlistRemoteDataSource {
  List<Map<String, dynamic>> rows = const [];
  Object? error;
  String? insertedProductId;
  String? deletedProductId;
  int insertCalls = 0;
  int deleteCalls = 0;

  @override
  Future<List<Map<String, dynamic>>> fetchProductIds() {
    _throwIfNeeded();
    return Future<List<Map<String, dynamic>>>.value(rows);
  }

  @override
  Future<void> insertItem({required String productId}) {
    insertCalls += 1;
    insertedProductId = productId;
    _throwIfNeeded();
    return Future<void>.value();
  }

  @override
  Future<void> deleteItem({required String productId}) {
    deleteCalls += 1;
    deletedProductId = productId;
    _throwIfNeeded();
    return Future<void>.value();
  }

  void _throwIfNeeded() {
    final thrown = error;
    if (thrown != null) {
      throw thrown;
    }
  }
}
