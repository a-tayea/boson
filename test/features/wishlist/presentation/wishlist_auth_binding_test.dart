import 'dart:async';

import 'package:boson/core/error/result.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:boson/features/wishlist/domain/use_cases/wishlist_use_cases.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_bloc.dart';
import 'package:boson/features/wishlist/presentation/wishlist_auth_binding.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockWishlistRepository extends Mock implements WishlistRepository {}

class _MockCatalogRepository extends Mock implements CatalogRepository {}

const _alice = AppUser(id: 'alice', email: 'alice@example.com');
const _renamed = AppUser(id: 'alice', email: 'alice+new@example.com');

void main() {
  late _MockAuthRepository authRepository;
  late _MockWishlistRepository wishlistRepository;
  late _MockCatalogRepository catalogRepository;
  late StreamController<AuthChange> changes;
  late AuthBloc authBloc;
  late WishlistBloc wishlistBloc;
  var loads = 0;

  setUp(() {
    authRepository = _MockAuthRepository();
    wishlistRepository = _MockWishlistRepository();
    catalogRepository = _MockCatalogRepository();
    changes = StreamController<AuthChange>.broadcast();
    loads = 0;
    when(authRepository.watchAuthChanges).thenAnswer((_) => changes.stream);
    when(authRepository.getCurrentUser).thenAnswer((_) => const Ok(null));
    when(authRepository.signOut).thenAnswer((_) async => const Ok<void>(null));
    when(authRepository.captureSignOutFence).thenReturn(0);
    when(() => authRepository.discardRecoveryAttempt(any())).thenReturn(null);
    when(() => authRepository.signOutRecoveryIfCurrent(any()))
        .thenAnswer((_) async => const Ok(false));
    when(wishlistRepository.getProductIds).thenAnswer((_) async {
      loads += 1;
      return const Ok(<String>[]);
    });
    when(() => catalogRepository.getListingsByIds(any()))
        .thenAnswer((_) async => const Ok(<ProductListing>[]));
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
    wishlistBloc = WishlistBloc(
      getWishlistProductIds: GetWishlistProductIds(wishlistRepository),
      setWishlistItem: SetWishlistItem(wishlistRepository),
      getListingsByIds: GetListingsByIds(catalogRepository),
    );
  });

  tearDown(() async {
    await wishlistBloc.close();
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
    });
  }

  Future<void> show(WidgetTester tester) {
    return tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: BlocProvider<WishlistBloc>.value(
          value: wishlistBloc,
          child: const WishlistAuthBinding(child: SizedBox.shrink()),
        ),
      ),
    );
  }

  testWidgets('a session that is already authenticated loads once', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await send(tester, const AuthChangeSignedIn(_alice));
    expect(authBloc.state, const Authenticated(_alice));

    await show(tester);
    await tester.pump();

    expect(loads, 1);
    await send(tester, const AuthChangeRefreshed(_alice));
    await tester.pump();
    expect(loads, 1);
  });

  testWidgets('entering authenticated loads once and a refresh does not', (
    tester,
  ) async {
    await show(tester);
    expect(loads, 0);

    await send(tester, const AuthChangeSignedIn(_alice));
    await tester.pump();
    expect(authBloc.state, const Authenticated(_alice));
    expect(loads, 1);

    await send(tester, const AuthChangeRefreshed(_alice));
    await tester.pump();
    expect(loads, 1);

    await send(tester, const AuthChangeUserUpdated(_renamed));
    await tester.pump();
    expect(authBloc.state, const Authenticated(_renamed));
    expect(loads, 1);
  });
}
