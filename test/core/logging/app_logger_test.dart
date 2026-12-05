import 'package:boson/core/logging/app_logger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> records;
  late AppLogger logger;

  setUp(() {
    records = [];
    logger = AppLogger(sink: records.add);
  });

  group('allowlist', () {
    test('emits nothing for an unknown event', () {
      logger.log('debug', {
        AppLogger.exceptionType: 'user@example.com',
        'message': 'Bearer secret-token',
      });

      expect(records, isEmpty);
    });

    test('drops an unknown key and keeps the allowlisted value', () {
      logger.log(AppLogger.supabaseHealthFailed, {
        AppLogger.failureKind: 'NetworkFailure',
        'url': 'https://secret.example/auth',
        'body': 'user@example.com',
      });

      expect(records, [
        '${AppLogger.supabaseHealthFailed} '
            '${AppLogger.failureKind}=NetworkFailure',
      ]);
    });

    test('emits metadata in a stable key order', () {
      logger.log(AppLogger.unhandledFrameworkError, {
        AppLogger.failureKind: 'UnexpectedFailure',
        AppLogger.exceptionType: 'StateError',
      });

      expect(
        records.single,
        'unhandled_framework_error '
        'exception_type=StateError failure_kind=UnexpectedFailure',
      );
    });
  });

  group('handlers', () {
    test('framework record has the type and not the exception message', () {
      logger.logUnhandledFrameworkError(
        const FormatException('user@example.com failed at +201012345678'),
      );

      expect(records.single, contains('unhandled_framework_error'));
      expect(records.single, contains('exception_type=FormatException'));
      expect(records.single, isNot(contains('user@example.com')));
      expect(records.single, isNot(contains('+201012345678')));
      expect(records.single, isNot(contains('failed at')));
    });

    test('platform record has the type and not the exception message', () {
      logger.logUnhandledPlatformError(ArgumentError('Bearer secret-token'));

      expect(records.single, contains('unhandled_platform_error'));
      expect(records.single, contains('exception_type=ArgumentError'));
      expect(records.single, isNot(contains('Bearer')));
      expect(records.single, isNot(contains('secret-token')));
    });
  });

  group('redaction', () {
    test('scrubs an email, a +20 phone, and a bearer token', () {
      logger.log(AppLogger.unhandledFrameworkError, {
        AppLogger.exceptionType:
            'user@example.com +201012345678 Bearer secret-token',
      });

      final record = records.single;
      expect(record, contains('unhandled_framework_error'));
      expect(record, contains('exception_type='));
      expect(record, isNot(contains('user@example.com')));
      expect(record, isNot(contains('+201012345678')));
      expect(record, isNot(contains('secret-token')));
      expect(record, isNot(contains('Bearer')));
    });

    test('scrubs a spaced +20 phone inside an allowlisted value', () {
      logger.log(AppLogger.supabaseHealthFailed, {
        AppLogger.failureKind: 'call +20 10 1234 5678',
      });

      expect(records.single, isNot(contains('+20')));
      expect(records.single, isNot(contains('1234')));
      expect(records.single, contains('[redacted]'));
    });

    test('leaves a safe type name and failure kind unchanged', () {
      logger.log(AppLogger.supabaseHealthFailed, {
        AppLogger.exceptionType: 'TimeoutException',
        AppLogger.failureKind: 'NetworkFailure',
      });

      expect(
        records.single,
        'supabase_health_failed exception_type=TimeoutException '
        'failure_kind=NetworkFailure',
      );
    });
  });
}
