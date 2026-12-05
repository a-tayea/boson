import 'dart:async';
import 'dart:io';

// `ClientException` is not re-exported. `http` stays transitive.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'failure.dart';

/// PostgREST's "Cannot coerce the result to a single JSON object" code.
const _noRows = 'PGRST116';

/// Database `HINT` values, matched exactly. The exception message is not read.
const _hintFailures = <String, Failure>{
  'INSUFFICIENT_STOCK': StockFailure(),
  'ITEM_UNAVAILABLE': StockFailure(),
  'TOTAL_CHANGED': PriceChangedFailure(),
  'CART_EMPTY': ValidationFailure(),
  'ADDRESS_REQUIRED': ValidationFailure(),
  'PHONE_REQUIRED': ValidationFailure(),
  'CANNOT_CANCEL': ValidationFailure(),
  'INVALID_QUANTITY': ValidationFailure(),
  'NOT_AUTHENTICATED': AuthFailure(),
  'IDEMPOTENCY_KEY_REQUIRED': UnexpectedFailure(),
};

/// Maps a caught operational exception to a [Failure].
///
/// [PostgrestException.hint] selects the failure. A hint string that appears
/// only in the message does not. [AuthRetryableFetchException] is a transport
/// failure even though it extends [AuthException]. Programming errors are
/// rethrown so they are not stored as [UnexpectedFailure].
Failure mapException(Object error) {
  if (error is Error) {
    throw error;
  }

  return switch (error) {
    AuthRetryableFetchException() => const NetworkFailure(),
    SocketException() ||
    HttpException() ||
    TlsException() ||
    TimeoutException() ||
    ClientException() => const NetworkFailure(),
    AuthException() => const AuthFailure(),
    PostgrestException(:final hint, :final code) => _failureForPostgrest(
      hint: hint,
      code: code,
    ),
    Exception() => const UnexpectedFailure(),
    _ => throw error,
  };
}

Failure _failureForPostgrest({required String? hint, required String? code}) {
  final mapped = hint == null ? null : _hintFailures[hint];
  if (mapped != null) {
    return mapped;
  }
  if (code == _noRows) {
    return const NotFoundFailure();
  }
  // Numeric PostgREST codes such as 500 are unmapped server failures.
  return const ServerFailure();
}
