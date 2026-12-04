import 'dart:async';
import 'dart:io';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/failure_mapper.dart';
import 'package:boson/core/error/result.dart';
import 'package:flutter_test/flutter_test.dart';

// `ClientException` is not re-exported. `http` stays transitive.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('Result', () {
    test('Ok carries the success value', () {
      const result = Ok<int>(2);

      expect(result, isA<Ok<int>>());
      expect(result.value, 2);
    });

    test('Err carries the typed failure', () {
      const result = Err<int>(NetworkFailure());

      expect(result, isA<Err<int>>());
      expect(result.failure, isA<NetworkFailure>());
    });
  });

  group('database hints', () {
    final hintCases = <String, Type>{
      'INSUFFICIENT_STOCK': StockFailure,
      'ITEM_UNAVAILABLE': StockFailure,
      'TOTAL_CHANGED': PriceChangedFailure,
      'CART_EMPTY': ValidationFailure,
      'ADDRESS_REQUIRED': ValidationFailure,
      'PHONE_REQUIRED': ValidationFailure,
      'CANNOT_CANCEL': ValidationFailure,
      'INVALID_QUANTITY': ValidationFailure,
      'NOT_AUTHENTICATED': AuthFailure,
      'IDEMPOTENCY_KEY_REQUIRED': UnexpectedFailure,
      'CART_MISSING': ServerFailure,
      'STATUS_LOCKED': ServerFailure,
    };

    for (final entry in hintCases.entries) {
      test('${entry.key} maps to ${entry.value}', () {
        final failure = mapException(
          PostgrestException(message: 'INSUFFICIENT_STOCK', hint: entry.key),
        );

        expect(failure.runtimeType, entry.value);
      });
    }

    test('a hint that appears only in the message stays a server failure', () {
      final failure = mapException(
        const PostgrestException(message: 'INSUFFICIENT_STOCK', hint: null),
      );

      expect(failure, isA<ServerFailure>());
    });

    test('a hint that does not match exactly stays a server failure', () {
      final failure = mapException(
        const PostgrestException(
          message: 'db error',
          hint: 'insufficient_stock',
        ),
      );

      expect(failure, isA<ServerFailure>());
    });

    test('a known hint wins over PGRST116', () {
      final failure = mapException(
        const PostgrestException(
          message: 'no rows',
          code: 'PGRST116',
          hint: 'INSUFFICIENT_STOCK',
        ),
      );

      expect(failure, isA<StockFailure>());
    });
  });

  group('PostgREST codes', () {
    test('PGRST116 with no known hint is not found', () {
      final failure = mapException(
        const PostgrestException(
          message: 'JSON object requested, multiple (or no) rows returned',
          code: 'PGRST116',
        ),
      );

      expect(failure, isA<NotFoundFailure>());
    });

    test('HTTP 500 with no hint is a server failure', () {
      final failure = mapException(
        const PostgrestException(message: 'gateway', code: '500'),
      );

      expect(failure, isA<ServerFailure>());
    });
  });

  group('transport and auth exceptions', () {
    test('a socket exception is a network failure', () {
      expect(
        mapException(const SocketException('failed')),
        isA<NetworkFailure>(),
      );
    });

    test('a timeout is a network failure', () {
      expect(
        mapException(TimeoutException('timed out')),
        isA<NetworkFailure>(),
      );
    });

    test('an HTTP client exception is a network failure', () {
      expect(
        mapException(ClientException('connection closed')),
        isA<NetworkFailure>(),
      );
    });

    test('a retryable auth fetch is a network failure', () {
      expect(
        mapException(AuthRetryableFetchException()),
        isA<NetworkFailure>(),
      );
    });

    test('an auth exception is an auth failure', () {
      expect(
        mapException(
          const AuthException('INSUFFICIENT_STOCK', statusCode: '500'),
        ),
        isA<AuthFailure>(),
      );
    });
  });

  group('unexpected exceptions', () {
    test('an unknown exception is an unexpected failure', () {
      expect(
        mapException(const FormatException('not json')),
        isA<UnexpectedFailure>(),
      );
    });

    test('a programming error propagates', () {
      expect(
        () => mapException(ArgumentError('bad argument')),
        throwsArgumentError,
      );
    });
  });
}
