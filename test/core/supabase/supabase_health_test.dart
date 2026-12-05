import 'dart:async';
import 'dart:io';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/logging/app_logger.dart';
import 'package:boson/core/supabase/supabase_health.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const publishableKey = 'sb_publishable_test_value';
  final healthUri = Uri.parse('http://127.0.0.1:54321/auth/v1/health');

  group('supabaseAuthHealthUri', () {
    test('appends the Auth health path', () {
      expect(supabaseAuthHealthUri('http://127.0.0.1:54321'), healthUri);
    });

    test('keeps a single slash when the url already ends with one', () {
      expect(supabaseAuthHealthUri('http://127.0.0.1:54321/'), healthUri);
    });
  });

  group('SupabaseHealthCheck', () {
    test('returns Ok and does not log when the status is 200', () async {
      final lines = <String>[];
      final check = _check(lines: lines, request: (uri, apiKey) async => 200);

      final result = await check.check();

      expect(result, isA<Ok<void>>());
      expect(lines, isEmpty);
    });

    test('passes the health uri and publishable key to the request', () async {
      Uri? seenUri;
      String? seenKey;
      final check = _check(
        lines: [],
        request: (uri, apiKey) async {
          seenUri = uri;
          seenKey = apiKey;
          return 200;
        },
      );

      await check.check();

      expect(seenUri, healthUri);
      expect(seenKey, publishableKey);
    });

    test('maps HTTP 500 to ServerFailure', () async {
      final lines = <String>[];
      final check = _check(lines: lines, request: (uri, apiKey) async => 500);

      final result = await check.check();

      expect(result, isA<Err<void>>());
      expect((result as Err<void>).failure, isA<ServerFailure>());
      expect(lines, ['supabase_health_failed failure_kind=ServerFailure']);
    });

    test(
      'maps HTTP 599 to ServerFailure and 404 to UnexpectedFailure',
      () async {
        final server = await _check(
          lines: [],
          request: (uri, apiKey) async => 599,
        ).check();
        final missing = await _check(
          lines: [],
          request: (uri, apiKey) async => 404,
        ).check();

        expect((server as Err<void>).failure, isA<ServerFailure>());
        expect((missing as Err<void>).failure, isA<UnexpectedFailure>());
      },
    );

    test('maps a socket failure to NetworkFailure without the host', () async {
      final lines = <String>[];
      final check = _check(
        lines: lines,
        request: (uri, apiKey) => throw const SocketException('127.0.0.1'),
      );

      final result = await check.check();

      expect((result as Err<void>).failure, isA<NetworkFailure>());
      expect(lines, ['supabase_health_failed failure_kind=NetworkFailure']);
      expect(lines.single, isNot(contains('127.0.0.1')));
    });

    test('maps a timeout to NetworkFailure', () async {
      final check = _check(
        lines: [],
        request: (uri, apiKey) => throw TimeoutException('timed out'),
      );

      final result = await check.check();

      expect((result as Err<void>).failure, isA<NetworkFailure>());
    });

    test('a programming error is rethrown and not logged', () async {
      final lines = <String>[];
      final check = _check(
        lines: lines,
        request: (uri, apiKey) => throw ArgumentError('bad probe'),
      );

      await expectLater(check.check(), throwsArgumentError);
      expect(lines, isEmpty);
    });
  });
}

SupabaseHealthCheck _check({
  required List<String> lines,
  required SupabaseHealthRequest request,
}) {
  return SupabaseHealthCheck(
    healthUri: Uri.parse('http://127.0.0.1:54321/auth/v1/health'),
    publishableKey: 'sb_publishable_test_value',
    request: request,
    logger: AppLogger(sink: lines.add),
  );
}
