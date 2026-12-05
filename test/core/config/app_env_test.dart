import 'package:boson/core/config/app_env.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const publishableKey = 'sb_publishable_test_value';

  group('AppEnv.fromValues', () {
    test('returns the trimmed url and key', () {
      final env = AppEnv.fromValues(
        supabaseUrl: '  http://127.0.0.1:54321  ',
        supabasePublishableKey: '  $publishableKey  ',
      );

      expect(env.supabaseUrl, 'http://127.0.0.1:54321');
      expect(env.supabasePublishableKey, publishableKey);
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
  });
}
