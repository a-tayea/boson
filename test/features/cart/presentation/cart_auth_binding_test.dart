import 'dart:async';

import 'package:boson/core/error/result.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/entities/sign_up_outcome.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_merge_result.dart';
import 'package:boson/features/cart/domain/repositories/cart_repository.dart';
import 'package:boson/features/cart/domain/use_cases/cart_use_cases.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/cart/presentation/bloc/cart_state.dart';
import 'package:boson/features/cart/presentation/cart_auth_binding.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockCartRepository extends Mock implements CartRepository {}

class _MockCatalogRepository extends Mock implements CatalogRepository {}

const _alice = AppUser(id: 'alice', email: 'alice@example.com');
const _renamed = AppUser(id: 'alice', email: 'alice+new@example.com');

void main() {
  late _MockAuthRepository authRepository;
  late _MockCartRepository cartRepository;
  late _MockCatalogRepository catalogRepository;
  late StreamController<AuthChange> changes;
  late AuthBloc authBloc;
  late CartBloc cartBloc;
  var loads = 0;
  var guestReads = 0;
  var merges = 0;

  setUpAll(() {
    registerFallbackValue(<GuestCartItem>[]);
    registerFallbackValue(<String>[]);
  });

  setUp(() {
    authRepository = _MockAuthRepository();
    cartRepository = _MockCartRepository();
    catalogRepository = _MockCatalogRepository();
    changes = StreamController<AuthChange>.broadcast();
    loads = 0;
    guestReads = 0;
    merges = 0;
    when(authRepository.watchAuthChanges).thenAnswer((_) => changes.stream);
    when(authRepository.getCurrentUser).thenAnswer((_) => const Ok(null));
    when(authRepository.signOut).thenAnswer((_) async => const Ok<void>(null));
    when(authRepository.captureSignOutFence).thenReturn(0);
    when(() => authRepository.discardRecoveryAttempt(any())).thenReturn(null);
    when(() => authRepository.signOutRecoveryIfCurrent(any()))
        .thenAnswer((_) async => const Ok(false));
    when(
      () => authRepository.signUp(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => const Ok(SignUpConfirmationPending()));
    when(cartRepository.getCart).thenAnswer((_) async {
      loads += 1;
      return const Ok(<CartLine>[]);
    });
    when(cartRepository.flushGuestWrites)
        .thenAnswer((_) async => const Ok<void>(null));
    when(cartRepository.readGuestCart).thenAnswer((_) async {
      guestReads += 1;
      return const Ok(<GuestCartItem>[]);
    });
    when(() => cartRepository.writeGuestCart(any()))
        .thenAnswer((_) async => const Ok<void>(null));
    when(cartRepository.clearGuestCart)
        .thenAnswer((_) async => const Ok<void>(null));
    when(() => cartRepository.mergeGuestCart(any())).thenAnswer((_) async {
      merges += 1;
      return const Ok(
        GuestCartMergeResult(cart: [], adjusted: [], removed: []),
      );
    });
    when(() => catalogRepository.getVariantsByIds(any()))
        .thenAnswer((_) async => const Ok(<ProductVariantListing>[]));
    authBloc = AuthBloc(
      signIn: SignIn(authRepository),
      signUp: SignUp(authRepository),
      signOut: SignOut(authRepository),
      captureSignOutFence: CaptureSignOutFence(authRepository),
      discardRecoveryAttempt: DiscardRecoveryAttempt(authRepository),
      signOutRecoveryIfCurrent: SignOutRecoveryIfCurrent(authRepository),
      updatePassword: UpdatePassword(authRepository),
      getCurrentUser: GetCurrentUser(authRepository),
      watchAuthChanges: WatchAuthChanges(authRepository),
    );
    cartBloc = CartBloc(
      getCart: GetCart(cartRepository),
      setCartQuantity: SetCartQuantity(cartRepository),
      removeCartItem: RemoveCartItem(cartRepository),
      readGuestCart: ReadGuestCart(cartRepository),
      writeGuestCart: WriteGuestCart(cartRepository),
      clearGuestCart: ClearGuestCart(cartRepository),
      flushGuestWrites: FlushGuestWrites(cartRepository),
      mergeGuestCart: MergeGuestCart(cartRepository),
      getVariantsByIds: GetVariantsByIds(catalogRepository),
    );
  });

  tearDown(() async {
    await cartBloc.close();
    await authBloc.close();
    await changes.close();
  });

  Future<void> send(WidgetTester tester, AuthChange change) {
    return tester.runAsync(() async {
      changes.add(change);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
    });
  }

  Future<void> show(WidgetTester tester) {
    return tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: BlocProvider<CartBloc>.value(
          value: cartBloc,
          child: const CartAuthBinding(child: SizedBox.shrink()),
        ),
      ),
    );
  }

  Future<void> settleCart(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
  }

  testWidgets('a session that is already authenticated loads once', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await send(tester, const AuthChangeSignedIn(_alice));
    expect(authBloc.state, const Authenticated(_alice));

    await show(tester);
    await settleCart(tester);

    expect(loads, 1);
    expect(merges, 0);
    await send(tester, const AuthChangeRefreshed(_alice));
    await tester.pump();
    expect(loads, 1);
  });

  testWidgets(
    'a restored authenticated session with leftover guest items merges once and a refresh does not',
    (tester) async {
      const leftover = GuestCartItem(
        variantId: 'a3000000-0000-4000-8000-000000000001',
        qty: 2,
      );
      var mergedItems = <GuestCartItem>[];
      when(cartRepository.readGuestCart).thenAnswer((_) async {
        guestReads += 1;
        return const Ok(<GuestCartItem>[leftover]);
      });
      when(() => cartRepository.mergeGuestCart(any()))
          .thenAnswer((invocation) async {
            merges += 1;
            mergedItems = List<GuestCartItem>.of(
              invocation.positionalArguments.single as List<GuestCartItem>,
            );
            return Ok(
              GuestCartMergeResult(
                cart: [
                  CartLine(
                    id: 'line-1',
                    createdAt: DateTime.utc(2026, 1, 1),
                    variantId: leftover.variantId,
                    productId: 'a2000000-0000-4000-8000-000000000001',
                    quantity: leftover.qty,
                    unitPricePiasters: 4899000,
                    name: 'Galaxy Phone',
                    color: 'Black',
                    storageOrSize: '256 GB',
                    thumbnailPath: 'phones/galaxy.png',
                    stock: 8,
                    isAvailable: true,
                    isShort: false,
                  ),
                ],
                adjusted: const [],
                removed: const [],
              ),
            );
          });

      await tester.pumpWidget(const SizedBox.shrink());
      await send(tester, const AuthChangeSignedIn(_alice));
      expect(authBloc.state, const Authenticated(_alice));

      await show(tester);
      await settleCart(tester);

      expect(merges, 1);
      expect(mergedItems, [leftover]);
      expect(loads, 0);
      expect(cartBloc.state, isA<CartReady>());
      expect((cartBloc.state as CartReady).isGuest, isFalse);

      await send(tester, const AuthChangeRefreshed(_alice));
      await tester.pump();
      expect(merges, 1);
      expect(loads, 0);
    },
  );

  testWidgets('entering authenticated loads once and a refresh does not', (
    tester,
  ) async {
    await show(tester);
    expect(loads, 0);

    await send(tester, const AuthChangeSignedIn(_alice));
    await settleCart(tester);
    expect(authBloc.state, const Authenticated(_alice));
    expect(loads, 1);
    expect(merges, 0);

    await send(tester, const AuthChangeRefreshed(_alice));
    await tester.pump();
    expect(loads, 1);

    await send(tester, const AuthChangeUserUpdated(_renamed));
    await tester.pump();
    expect(authBloc.state, const Authenticated(_renamed));
    expect(loads, 1);
  });

  testWidgets('the binding dispatches CartAuthChanged only', (tester) async {
    await show(tester);
    await send(tester, const AuthChangeSignedOut());
    await settleCart(tester);

    expect(authBloc.state, const Unauthenticated());
    expect(guestReads, greaterThan(0));
    expect(loads, 0);
    expect(merges, 0);
    expect(cartBloc.state, isA<CartReady>());
    expect((cartBloc.state as CartReady).isGuest, isTrue);
  });

  testWidgets('first Unauthenticated loads the guest cart', (tester) async {
    await show(tester);
    await send(tester, const AuthChangeSignedOut());
    await settleCart(tester);

    expect(authBloc.state, const Unauthenticated());
    expect(guestReads, 1);
    expect(loads, 0);
    expect(merges, 0);
    expect((cartBloc.state as CartReady).isGuest, isTrue);
  });

  testWidgets(
    'PasswordRecovery while CartInitial loads the guest cart and does not merge',
    (tester) async {
      await show(tester);
      expect(cartBloc.state, const CartInitial());

      await send(
        tester,
        const AuthChangeRecovery(_alice, attempt: 1, isLatestAttempt: true),
      );
      await settleCart(tester);

      expect(authBloc.state, isA<PasswordRecovery>());
      expect(cartBloc.state, isA<CartReady>());
      expect((cartBloc.state as CartReady).isGuest, isTrue);
      expect(guestReads, greaterThan(0));
      expect(loads, 0);
      expect(merges, 0);
    },
  );

  testWidgets(
    'EmailConfirmationPending while CartInitial loads the guest cart and does not merge',
    (tester) async {
      await show(tester);
      expect(cartBloc.state, const CartInitial());

      authBloc.add(
        const SignUpRequested(
          email: 'alice@example.com',
          password: 'pw-12345678',
        ),
      );
      await settleCart(tester);
      await tester.runAsync(() async {
        if (cartBloc.state is! CartReady) {
          await cartBloc.stream
              .firstWhere((state) => state is CartReady)
              .timeout(const Duration(seconds: 2));
        }
      });
      await tester.pump();

      expect(authBloc.state, const EmailConfirmationPending());
      expect(cartBloc.state, isA<CartReady>());
      expect((cartBloc.state as CartReady).isGuest, isTrue);
      expect(guestReads, greaterThan(0));
      expect(loads, 0);
      expect(merges, 0);
    },
  );

  testWidgets(
    'PasswordRecovery and EmailConfirmationPending do not merge or load get_cart',
    (tester) async {
      await show(tester);
      await send(tester, const AuthChangeSignedIn(_alice));
      await settleCart(tester);
      expect(loads, 1);

      await send(
        tester,
        const AuthChangeRecovery(_alice, attempt: 1, isLatestAttempt: true),
      );
      await settleCart(tester);
      expect(authBloc.state, isA<PasswordRecovery>());
      expect(loads, 1);
      expect(merges, 0);
      expect((cartBloc.state as CartReady).isGuest, isFalse);

      authBloc.add(
        const SignUpRequested(
          email: 'alice@example.com',
          password: 'pw-12345678',
        ),
      );
      await settleCart(tester);
      expect(authBloc.state, const EmailConfirmationPending());
      expect(merges, 0);
      expect((cartBloc.state as CartReady).isGuest, isFalse);
    },
  );
}
