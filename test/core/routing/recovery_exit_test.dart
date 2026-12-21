import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/routing/app_router.dart';
import 'package:boson/core/routing/auth_router_refresh.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/auth/presentation/sign_out_reset.dart';
import 'package:boson/features/cart/domain/repositories/cart_repository.dart';
import 'package:boson/features/cart/domain/use_cases/cart_use_cases.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/bloc/home_product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockCartRepository extends Mock implements CartRepository {}

class _Scope extends Cubit<int> {
  _Scope() : super(0);

  void reset() => emit(state + 1);
}

const _password = 'pw-12345678';
const _alice = AppUser(id: 'alice', email: 'alice@example.com');

void main() {
  late _MockAuthRepository repository;
  late StreamController<AuthChange> changes;
  late AuthBloc bloc;
  late AuthRouterRefresh refresh;
  late GoRouter router;
  late CartBloc cartBloc;
  late _Scope scope;

  setUp(() {
    repository = _MockAuthRepository();
    changes = StreamController<AuthChange>.broadcast();
    when(repository.watchAuthChanges).thenAnswer((_) => changes.stream);
    when(repository.getCurrentUser).thenReturn(const Ok(_alice));
    when(repository.signOut).thenAnswer((_) async => const Ok<void>(null));
    when(repository.captureSignOutFence).thenReturn(0);
    when(() => repository.discardRecoveryAttempt(any())).thenReturn(null);
    when(() => repository.signOutRecoveryIfCurrent(any()))
        .thenAnswer((_) async => const Ok(false));
    when(() => repository.updatePassword(password: _password))
        .thenAnswer((_) async => const Ok(_alice));
    scope = _Scope();
    bloc = AuthBloc(
      signIn: SignIn(repository),
      signUp: SignUp(repository),
      signOut: SignOut(repository),
      captureSignOutFence: CaptureSignOutFence(repository),
      discardRecoveryAttempt: DiscardRecoveryAttempt(repository),
      signOutRecoveryIfCurrent: SignOutRecoveryIfCurrent(repository),
      updatePassword: UpdatePassword(repository),
      getCurrentUser: GetCurrentUser(repository),
      watchAuthChanges: WatchAuthChanges(repository),
    );
    refresh = AuthRouterRefresh(bloc.stream);
    final cartRepository = _MockCartRepository();
    cartBloc = CartBloc(
      getCart: GetCart(cartRepository),
      setCartQuantity: SetCartQuantity(cartRepository),
      removeCartItem: RemoveCartItem(cartRepository),
      readGuestCart: ReadGuestCart(cartRepository),
      writeGuestCart: WriteGuestCart(cartRepository),
      clearGuestCart: ClearGuestCart(cartRepository),
      flushGuestWrites: FlushGuestWrites(cartRepository),
      mergeGuestCart: MergeGuestCart(cartRepository),
      getVariantsByIds: GetVariantsByIds(const _IdleCatalog()),
    );
    router = buildAppRouter(
      refreshListenable: refresh,
      readAuthState: () => bloc.state,
      requestSignOut: () => bloc.add(const SignOutRequested()),
    );
  });

  tearDown(() async {
    router.dispose();
    refresh.dispose();
    await bloc.close();
    await cartBloc.close();
    await changes.close();
    await scope.close();
  });

  Future<void> pumpRouter(WidgetTester tester) {
    return tester.pumpWidget(
      RepositoryProvider<CatalogImageUrls>.value(
        value: const CatalogImageUrls('http://10.0.2.2:54321'),
        child: BlocProvider<CartBloc>.value(
          value: cartBloc,
          child: BlocProvider(
            create: (_) => HomeProductListBloc(
              getCategories: GetCategories(const _IdleCatalog()),
              getProducts: GetProducts(const _IdleCatalog()),
            ),
            child: BlocProvider.value(
              value: bloc,
              child: SignOutResetListener(
                onSignedOut: scope.reset,
                child: MaterialApp.router(
                  theme: bosonTheme,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  routerConfig: router,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The session stream and the bloc listen from [setUp], outside this clock.
  Future<void> send(WidgetTester tester, AuthChange change) {
    return tester
        .runAsync(() async {
          changes.add(change);
          await Future<void>.delayed(Duration.zero);
          await Future<void>.delayed(Duration.zero);
          await Future<void>.delayed(Duration.zero);
        })
        .then((_) {});
  }

  Future<void> flushReal(WidgetTester tester) {
    return tester
        .runAsync(() async {
          await Future<void>.delayed(Duration.zero);
          await Future<void>.delayed(Duration.zero);
          await Future<void>.delayed(Duration.zero);
        })
        .then((_) {});
  }

  String locationPath() => router.routeInformationProvider.value.uri.path;

  Future<void> openRecovery(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await send(
      tester,
      const AuthChangeRecovery(_alice, attempt: 1, isLatestAttempt: true),
    );
    expect(bloc.state, const PasswordRecovery(_alice));
    await pumpRouter(tester);
    await tester.pump();
    expect(locationPath(), '/reset/new');
  }

  /// One Back while recovery is held, then the same Back again before it ends.
  Future<void> backTwice(
    WidgetTester tester,
    Future<void> Function() back,
  ) async {
    final gate = Completer<Result<void>>();
    when(repository.signOut).thenAnswer((_) => gate.future);
    await openRecovery(tester);

    await back();
    await back();

    verify(repository.signOut).called(1);
    expect(locationPath(), '/reset/new');
    expect(scope.state, 0);

    gate.complete(const Ok<void>(null));
    await flushReal(tester);
    await tester.pump();
    await tester.pump();

    expect(bloc.state, const Unauthenticated());
    expect(locationPath(), '/');
    expect(scope.state, 1);
    verifyNever(repository.signOut);
  }

  testWidgets(
    'system back during recovery signs out once and then opens home',
    (tester) async {
      await backTwice(tester, () async {
        expect(await tester.binding.handlePopRoute(), isTrue);
        await tester.pump();
      });
    },
  );

  testWidgets(
    'navigator back during recovery signs out once and then opens home',
    (tester) async {
      await backTwice(tester, () async {
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump();
      });
    },
  );

  testWidgets('a successful password update opens home without signing out', (
    tester,
  ) async {
    await openRecovery(tester);

    await tester.runAsync(() async {
      bloc.add(const UpdatePasswordRequested(password: _password));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    await tester.pump();

    expect(bloc.state, const Authenticated(_alice));
    expect(locationPath(), '/');
    expect(scope.state, 0);
    verifyNever(repository.signOut);
  });
}

/// Empty catalog so Home can build when recovery ends on `/`.
final class _IdleCatalog implements CatalogRepository {
  const _IdleCatalog();

  @override
  Future<Result<List<Category>>> getCategories() {
    return Future.value(const Ok<List<Category>>([]));
  }

  @override
  Future<Result<List<ProductListing>>> getProducts(ProductListQuery query) {
    return Future.value(const Ok<List<ProductListing>>([]));
  }

  @override
  Future<Result<Product>> getProductDetails(String id) {
    return Future.value(const Err(NotFoundFailure()));
  }

  @override
  Future<Result<List<ProductListing>>> getListingsByIds(List<String> ids) {
    return Future.value(const Ok<List<ProductListing>>([]));
  }

  @override
  Future<Result<List<ProductVariantListing>>> getVariantsByIds(
    List<String> ids,
  ) {
    return Future.value(const Ok<List<ProductVariantListing>>([]));
  }
}
