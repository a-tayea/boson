import 'dart:async';

import 'package:boson/features/auth/data/recovery_attempt_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  const verifier = RecoveryAttemptStore.verifierKey;

  late _MemoryStorage memory;
  late RecoveryAttemptStore store;

  setUp(() {
    memory = _MemoryStorage();
    store = RecoveryAttemptStore(memory);
  });

  test('each verifier write gets the next attempt', () async {
    await store.setItem(key: 'other', value: 'ignored');
    await store.setItem(key: verifier, value: 'one/passwordRecovery');
    await store.setItem(key: verifier, value: 'two/passwordRecovery');

    expect(store.issuedAttempt, 2);
    expect(memory.values[verifier], 'two/passwordRecovery');
  });

  test(
    'a newer verifier survives the exchange that read the old one',
    () async {
      await store.setItem(key: verifier, value: 'one/passwordRecovery');
      expect(await store.getItem(key: verifier), 'one/passwordRecovery');

      await store.setItem(key: verifier, value: 'two/passwordRecovery');
      await store.removeItem(key: verifier);

      expect(await store.getItem(key: verifier), 'two/passwordRecovery');
    },
  );

  test('sign-out deletes a verifier it already covered', () async {
    await store.setItem(key: verifier, value: 'one/passwordRecovery');
    expect(store.captureSignOutFence(), 1);

    await store.removeItem(key: verifier);

    expect(await store.getItem(key: verifier), isNull);
  });

  test('sign-out keeps a verifier stored after the fence', () async {
    await store.setItem(key: verifier, value: 'one/passwordRecovery');
    await store.getItem(key: verifier);
    expect(store.captureSignOutFence(), 1);
    await store.setItem(key: verifier, value: 'two/passwordRecovery');

    await store.removeItem(key: verifier);

    expect(await store.getItem(key: verifier), 'two/passwordRecovery');
    expect(store.issuedAttempt, 2);
  });

  test(
    'a write during a read keeps the attempt of the value just read',
    () async {
      await store.setItem(key: verifier, value: 'one/passwordRecovery');
      final pause = Completer<void>();
      memory.pauseGet = pause;
      final read = store.getItem(key: verifier);
      await Future<void>.delayed(Duration.zero);
      final write = store.setItem(key: verifier, value: 'two/passwordRecovery');
      pause.complete();

      expect(await read, 'one/passwordRecovery');
      await write;
      final session = _session('token-a');
      store.bindRecoverySession(session);

      expect(memory.values[verifier], 'two/passwordRecovery');
      expect(
        store.stampFor(session),
        isA<RecoveryAttemptStamp>()
            .having((stamp) => stamp.attempt, 'attempt', 1)
            .having((stamp) => stamp.isLatestAttempt, 'latest', false),
      );
    },
  );

  test('a write during a delete keeps the newer verifier', () async {
    await store.setItem(key: verifier, value: 'one/passwordRecovery');
    final pause = Completer<void>();
    memory.pauseRemove = pause;
    final removal = store.removeItem(key: verifier);
    await Future<void>.delayed(Duration.zero);
    final write = store.setItem(key: verifier, value: 'two/passwordRecovery');
    pause.complete();
    await removal;
    await write;

    expect(memory.values[verifier], 'two/passwordRecovery');
    expect(store.issuedAttempt, 2);
  });

  test('a stamp stays until that attempt is discarded', () async {
    final first = _session('token-a');
    final second = _session('token-b');
    await store.setItem(key: verifier, value: 'one/passwordRecovery');
    await store.getItem(key: verifier);
    await store.setItem(key: verifier, value: 'two/passwordRecovery');
    store.bindRecoverySession(first);
    await store.getItem(key: verifier);
    store.bindRecoverySession(second);

    expect(
      store.stampFor(second),
      isA<RecoveryAttemptStamp>()
          .having((stamp) => stamp.attempt, 'attempt', 2)
          .having((stamp) => stamp.isLatestAttempt, 'latest', true),
    );
    expect(store.sessionFor(2), same(second));
    store.discardRecovery(2);

    expect(store.stampFor(second), isNull);
    expect(store.sessionFor(2), isNull);
    expect(
      store.stampFor(first),
      isA<RecoveryAttemptStamp>()
          .having((stamp) => stamp.attempt, 'attempt', 1)
          .having((stamp) => stamp.isLatestAttempt, 'latest', false),
    );
    expect(store.stampFor(_session('token-b')), isNull);
  });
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
  Completer<void>? pauseGet;
  Completer<void>? pauseRemove;

  @override
  Future<String?> getItem({required String key}) async {
    final pause = pauseGet;
    pauseGet = null;
    if (pause != null) {
      await pause.future;
    }
    return values[key];
  }

  @override
  Future<void> removeItem({required String key}) async {
    final pause = pauseRemove;
    pauseRemove = null;
    if (pause != null) {
      await pause.future;
    }
    values.remove(key);
  }

  @override
  Future<void> setItem({required String key, required String value}) async {
    values[key] = value;
  }
}
