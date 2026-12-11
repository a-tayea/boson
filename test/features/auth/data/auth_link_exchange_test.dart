import 'dart:async';

import 'package:boson/features/auth/data/auth_link_exchange.dart';
import 'package:boson/features/auth/data/recovery_attempt_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  const verifier = RecoveryAttemptStore.verifierKey;

  late _MemoryStorage memory;
  late RecoveryAttemptStore attempts;
  late StreamController<Uri> links;

  setUp(() {
    memory = _MemoryStorage();
    attempts = RecoveryAttemptStore(memory);
    links = StreamController<Uri>();
  });

  tearDown(() async {
    await links.close();
  });

  test('a cold-start link and a later link are each exchanged once', () async {
    final seen = <String>[];
    final exchange = AuthLinkExchange(
      links: links.stream,
      exchangeUrl: (uri) async {
        final code = _codeOf(uri);
        seen.add(code);
        return _response('token-$code');
      },
      attempts: attempts,
    );
    exchange.start();
    exchange.start();

    links.add(Uri.parse('io.github.atayea.boson://login-callback?code=cold'));
    links.add(Uri.parse('io.github.atayea.boson://login-callback?code=later'));
    links.add(
      Uri.parse('io.github.atayea.boson://login-callback#code=fragment'),
    );
    links.add(Uri.parse('https://example.com/product/1'));
    await _settle();

    expect(seen, ['cold', 'later', 'fragment']);
    await exchange.close();
  });

  test(
    'the second link waits, and each session keeps its own attempt',
    () async {
      await attempts.setItem(key: verifier, value: 'old/passwordRecovery');
      final firstGate = Completer<AuthSessionUrlResponse>();
      final started = Completer<void>();
      final seen = <String>[];
      final sessionB = _session('token-b');
      final exchange = AuthLinkExchange(
        links: links.stream,
        exchangeUrl: (uri) async {
          final code = uri.queryParameters['code']!;
          seen.add(code);
          await attempts.getItem(key: verifier);
          if (code == 'a') {
            if (!started.isCompleted) {
              started.complete();
            }
            final response = await firstGate.future;
            await attempts.removeItem(key: verifier);
            return response;
          }
          await attempts.removeItem(key: verifier);
          return _responseFor(sessionB);
        },
        attempts: attempts,
      );
      exchange.start();

      links.add(Uri.parse('io.github.atayea.boson://login-callback?code=a'));
      await started.future;
      await attempts.setItem(key: verifier, value: 'new/passwordRecovery');
      links.add(Uri.parse('io.github.atayea.boson://login-callback?code=b'));
      await _settle();
      expect(seen, ['a']);

      final sessionA = _session('token-a');
      firstGate.complete(_responseFor(sessionA));
      await _settle();

      expect(seen, ['a', 'b']);
      expect(memory.values[verifier], isNull);
      final stampA = attempts.stampFor(sessionA);
      final stampB = attempts.stampFor(sessionB);
      expect(stampA?.attempt, 1);
      expect(stampA?.isLatestAttempt, isFalse);
      expect(stampB?.attempt, 2);
      expect(stampB?.isLatestAttempt, isTrue);
      await exchange.close();
    },
  );

  test(
    'events can be read after both exchange futures have completed',
    () async {
      await attempts.setItem(key: verifier, value: 'one/passwordRecovery');
      final sessions = <String, Session>{};
      final exchange = AuthLinkExchange(
        links: links.stream,
        exchangeUrl: (uri) async {
          final code = uri.queryParameters['code']!;
          await attempts.getItem(key: verifier);
          if (code == 'b') {
            await attempts.setItem(
              key: verifier,
              value: 'two/passwordRecovery',
            );
            await attempts.getItem(key: verifier);
          }
          final session = _session('token-$code');
          sessions[code] = session;
          return _responseFor(session);
        },
        attempts: attempts,
      );
      exchange.start();

      links.add(Uri.parse('io.github.atayea.boson://login-callback?code=a'));
      await _settle();
      links.add(Uri.parse('io.github.atayea.boson://login-callback?code=b'));
      await _settle();

      expect(
        attempts.stampFor(sessions['b']!),
        isA<RecoveryAttemptStamp>()
            .having((stamp) => stamp.attempt, 'attempt', 2)
            .having((stamp) => stamp.isLatestAttempt, 'latest', true),
      );
      expect(attempts.stampFor(sessions['a']!)?.attempt, 1);
      await exchange.close();
    },
  );

  test('a rejected code does not block the next link', () async {
    final seen = <String>[];
    final exchange = AuthLinkExchange(
      links: links.stream,
      exchangeUrl: (uri) async {
        final code = uri.queryParameters['code']!;
        seen.add(code);
        if (code == 'bad') {
          throw AuthException('rejected');
        }
        return _response('token-ok');
      },
      attempts: attempts,
    );
    exchange.start();

    links.add(Uri.parse('io.github.atayea.boson://login-callback?code=bad'));
    links.add(Uri.parse('io.github.atayea.boson://login-callback?code=ok'));
    await _settle();

    expect(seen, ['bad', 'ok']);
    await exchange.close();
  });
}

String _codeOf(Uri uri) {
  return uri.queryParameters['code'] ??
      Uri.splitQueryString(uri.fragment)['code']!;
}

Future<void> _settle() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

AuthSessionUrlResponse _response(String accessToken) {
  return _responseFor(_session(accessToken));
}

AuthSessionUrlResponse _responseFor(Session session) {
  return AuthSessionUrlResponse(
    session: session,
    redirectType: AuthChangeEvent.passwordRecovery.name,
  );
}

Session _session(String accessToken) {
  return Session(
    accessToken: accessToken,
    tokenType: 'bearer',
    user: User(
      id: 'user-1',
      appMetadata: const {},
      userMetadata: null,
      aud: 'authenticated',
      email: 'ada@example.com',
      createdAt: '2026-01-01T00:00:00.000Z',
    ),
  );
}

final class _MemoryStorage extends GotrueAsyncStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> getItem({required String key}) async => values[key];

  @override
  Future<void> removeItem({required String key}) async {
    values.remove(key);
  }

  @override
  Future<void> setItem({required String key, required String value}) async {
    values[key] = value;
  }
}
