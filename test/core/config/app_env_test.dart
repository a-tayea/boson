import 'package:boson/core/config/app_env.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const publishableKey = 'sb_publishable_test_value';

  Matcher urlValidationError({required String rejectedUrl}) {
    return throwsA(
      isA<ArgumentError>().having(
        (error) => error.message,
        'message',
        allOf(
          contains('SUPABASE_URL'),
          isNot(contains(rejectedUrl)),
          isNot(contains(publishableKey)),
        ),
      ),
    );
  }

  group('AppEnv.fromValues', () {
    test('returns the trimmed url and key', () {
      final env = AppEnv.fromValues(
        supabaseUrl: '  http://127.0.0.1:54321  ',
        supabasePublishableKey: '  $publishableKey  ',
      );

      expect(env.supabaseUrl, 'http://127.0.0.1:54321');
      expect(env.supabasePublishableKey, publishableKey);
    });

    test('allows local http when requireHttps is false', () {
      final env = AppEnv.fromValues(
        supabaseUrl: 'http://127.0.0.1:54321',
        supabasePublishableKey: publishableKey,
        requireHttps: false,
      );

      expect(env.supabaseUrl, 'http://127.0.0.1:54321');
    });

    test('throws when the url is empty and does not echo the key', () {
      expect(
        () => AppEnv.fromValues(
          supabaseUrl: '   ',
          supabasePublishableKey: publishableKey,
        ),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('SUPABASE_URL'),
              isNot(contains('SUPABASE_PUBLISHABLE_KEY')),
              isNot(contains(publishableKey)),
            ),
          ),
        ),
      );
    });

    test('throws when the key is empty and does not echo the url', () {
      expect(
        () => AppEnv.fromValues(
          supabaseUrl: 'http://127.0.0.1:54321',
          supabasePublishableKey: '',
        ),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('SUPABASE_PUBLISHABLE_KEY'),
              isNot(contains('http://127.0.0.1:54321')),
            ),
          ),
        ),
      );
    });

    test('names both defines when both are missing', () {
      expect(
        () => AppEnv.fromValues(supabaseUrl: '', supabasePublishableKey: ''),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            'SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY must be set with --dart-define-from-file.',
          ),
        ),
      );
    });

    test('accepts a trimmed https url when requireHttps is true', () {
      final env = AppEnv.fromValues(
        supabaseUrl: '  https://example.supabase.co  ',
        supabasePublishableKey: '  $publishableKey  ',
        requireHttps: true,
      );

      expect(env.supabaseUrl, 'https://example.supabase.co');
      expect(env.supabasePublishableKey, publishableKey);
    });

    test('rejects an http url when requireHttps is true', () {
      const rejectedUrl = 'http://127.0.0.1:54321';
      expect(
        () => AppEnv.fromValues(
          supabaseUrl: rejectedUrl,
          supabasePublishableKey: publishableKey,
          requireHttps: true,
        ),
        urlValidationError(rejectedUrl: rejectedUrl),
      );
    });

    test('rejects a missing scheme when requireHttps is true', () {
      const rejectedUrl = 'example.supabase.co';
      expect(
        () => AppEnv.fromValues(
          supabaseUrl: rejectedUrl,
          supabasePublishableKey: publishableKey,
          requireHttps: true,
        ),
        urlValidationError(rejectedUrl: rejectedUrl),
      );
    });

    test('rejects an empty host when requireHttps is true', () {
      const rejectedUrl = 'https://';
      expect(
        () => AppEnv.fromValues(
          supabaseUrl: rejectedUrl,
          supabasePublishableKey: publishableKey,
          requireHttps: true,
        ),
        urlValidationError(rejectedUrl: rejectedUrl),
      );
    });
  });
}
