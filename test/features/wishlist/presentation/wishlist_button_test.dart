import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:boson/features/wishlist/domain/use_cases/wishlist_use_cases.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_bloc.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_event.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_state.dart';
import 'package:boson/features/wishlist/presentation/widgets/wishlist_button.dart';
import 'package:boson/features/wishlist/presentation/wishlist_error_binding.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockWishlistRepository extends Mock implements WishlistRepository {}

class _MockCatalogRepository extends Mock implements CatalogRepository {}

const _user = AppUser(id: 'alice', email: 'alice@example.com');
const _productId = 'a2000000-0000-4000-8000-000000000001';
const _productName = 'Galaxy Phone';
const _saveLabel = 'Save $_productName to wishlist';
const _removeLabel = 'Remove $_productName from wishlist';

void main() {
  late _MockAuthRepository authRepository;
  late _MockWishlistRepository wishlistRepository;
  late _MockCatalogRepository catalogRepository;
  late StreamController<AuthChange> authChanges;
  late AuthBloc authBloc;
  late WishlistBloc wishlistBloc;

  setUpAll(() {
    registerFallbackValue('');
  });

  setUp(() {
    authRepository = _MockAuthRepository();
    wishlistRepository = _MockWishlistRepository();
    catalogRepository = _MockCatalogRepository();
    authChanges = StreamController<AuthChange>.broadcast();
    when(authRepository.watchAuthChanges).thenAnswer((_) => authChanges.stream);
    when(authRepository.getCurrentUser).thenAnswer((_) => const Ok(null));
    when(authRepository.signOut).thenAnswer((_) async => const Ok<void>(null));
    when(authRepository.captureSignOutFence).thenReturn(0);
    when(() => authRepository.discardRecoveryAttempt(any())).thenReturn(null);
    when(() => authRepository.signOutRecoveryIfCurrent(any()))
        .thenAnswer((_) async => const Ok(false));
    when(wishlistRepository.getProductIds)
        .thenAnswer((_) async => const Ok(<String>[]));
    when(
      () => wishlistRepository.setItem(
        productId: any(named: 'productId'),
        isWishlisted: any(named: 'isWishlisted'),
      ),
    ).thenAnswer((_) async => const Ok(null));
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
    await authChanges.close();
  });

  Future<void> settleAuth(WidgetTester tester) {
    return tester.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
    });
  }

  Future<void> becomeGuest(WidgetTester tester) async {
    authBloc.add(const BootstrapTimedOut());
    await settleAuth(tester);
    expect(authBloc.state, const Unauthenticated());
  }

  Future<void> becomeSignedIn(WidgetTester tester) async {
    when(authRepository.getCurrentUser).thenAnswer((_) => const Ok(_user));
    authBloc.add(const BootstrapTimedOut());
    await settleAuth(tester);
    expect(authBloc.state, const Authenticated(_user));
  }

  Future<void> loadWishlist(WidgetTester tester) {
    return tester.runAsync(() async {
      wishlistBloc.add(const WishlistLoadRequested());
      await wishlistBloc.stream.firstWhere(
        (state) => state is WishlistReady || state is WishlistLoadFailure,
      );
    });
  }

  Future<GoRouter> pumpButton(
    WidgetTester tester, {
    String location = '/search',
    bool withErrorBinding = false,
  }) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/search',
          builder: (context, state) => const Scaffold(
            body: WishlistButton(
              productId: _productId,
              productName: _productName,
            ),
          ),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => const Text('Login marker'),
        ),
      ],
    );
    addTearDown(router.dispose);
    Widget app = MaterialApp.router(
      theme: bosonTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    );
    if (withErrorBinding) {
      app = MaterialApp.router(
        theme: bosonTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (context, child) {
          return WishlistErrorBinding(child: child ?? const SizedBox.shrink());
        },
      );
    }
    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: BlocProvider<WishlistBloc>.value(
          value: wishlistBloc,
          child: app,
        ),
      ),
    );
    await tester.pump();
    return router;
  }

  testWidgets('an unsaved product shows an outline heart', (tester) async {
    await becomeSignedIn(tester);
    await loadWishlist(tester);
    await pumpButton(tester);

    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsNothing);
    expect(find.bySemanticsLabel(_saveLabel), findsOneWidget);
  });

  testWidgets('a saved product shows a filled heart', (tester) async {
    when(wishlistRepository.getProductIds)
        .thenAnswer((_) async => const Ok([_productId]));
    await becomeSignedIn(tester);
    await loadWishlist(tester);
    await pumpButton(tester);

    expect(find.byIcon(Icons.favorite), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border), findsNothing);
    expect(find.bySemanticsLabel(_removeLabel), findsOneWidget);
  });

  testWidgets('the heart keeps a 48 dp target', (tester) async {
    await becomeGuest(tester);
    await pumpButton(tester);

    expect(
      tester.getSize(find.byType(IconButton)),
      const Size(BosonSpacing.touchTarget, BosonSpacing.touchTarget),
    );
  });

  testWidgets('a signed-in tap requests the opposite membership', (
    tester,
  ) async {
    await becomeSignedIn(tester);
    await loadWishlist(tester);
    await pumpButton(tester);

    await tester.tap(find.byType(WishlistButton));
    await tester.pump();

    verify(
      () =>
          wishlistRepository.setItem(productId: _productId, isWishlisted: true),
    ).called(1);
  });

  testWidgets('a signed-in tap fills the heart before the write returns', (
    tester,
  ) async {
    final write = Completer<Result<void>>();
    when(
      () => wishlistRepository.setItem(
        productId: any(named: 'productId'),
        isWishlisted: any(named: 'isWishlisted'),
      ),
    ).thenAnswer((_) => write.future);
    await becomeSignedIn(tester);
    await loadWishlist(tester);
    await pumpButton(tester);

    final filled = wishlistBloc.stream.firstWhere(
      (state) =>
          state is WishlistReady && state.wishlistedIds.contains(_productId),
    );
    await tester.tap(find.byType(WishlistButton));
    await tester.runAsync(() => filled.timeout(const Duration(seconds: 2)));
    await tester.pump();

    expect(find.byIcon(Icons.favorite), findsOneWidget);
    expect(find.bySemanticsLabel(_removeLabel), findsOneWidget);
    write.complete(const Ok(null));
    await tester.pump();
  });

  testWidgets('a guest tap shows the snackbar and does not write', (
    tester,
  ) async {
    await becomeGuest(tester);
    await pumpButton(tester);

    await tester.tap(find.byType(WishlistButton));
    await tester.pumpAndSettle();

    expect(find.text('Sign in to save favorites'), findsOneWidget);
    expect(find.widgetWithText(SnackBarAction, 'Sign in'), findsOneWidget);
    verifyNever(
      () => wishlistRepository.setItem(
        productId: any(named: 'productId'),
        isWishlisted: any(named: 'isWishlisted'),
      ),
    );
    verifyNever(wishlistRepository.getProductIds);
  });

  testWidgets('guest Sign in opens login with an encoded return path', (
    tester,
  ) async {
    await becomeGuest(tester);
    final router = await pumpButton(tester);

    await tester.tap(find.byType(WishlistButton));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SnackBarAction, 'Sign in'));
    await tester.pumpAndSettle();

    final login = Uri(
      path: '/login',
      queryParameters: const {'redirect': '/search'},
    );
    expect(router.routeInformationProvider.value.uri, login);
    expect(login.toString(), contains('redirect=%2Fsearch'));
    expect(find.text('Login marker'), findsOneWidget);
  });

  testWidgets('a tap during the first load does nothing', (tester) async {
    final ids = Completer<Result<List<String>>>();
    when(wishlistRepository.getProductIds).thenAnswer((_) => ids.future);
    await becomeSignedIn(tester);
    wishlistBloc.add(const WishlistLoadRequested());
    await tester.pump();
    expect(wishlistBloc.state, const WishlistLoading());
    await pumpButton(tester);

    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    await tester.tap(find.byType(WishlistButton));
    await tester.pump();

    verifyNever(
      () => wishlistRepository.setItem(
        productId: any(named: 'productId'),
        isWishlisted: any(named: 'isWishlisted'),
      ),
    );
    ids.complete(const Ok(<String>[]));
    await tester.pump();
  });

  testWidgets('a tap after load failure retries the id load', (tester) async {
    var loads = 0;
    when(wishlistRepository.getProductIds).thenAnswer((_) async {
      loads += 1;
      if (loads == 1) {
        return const Err(NetworkFailure());
      }
      return const Ok(<String>[]);
    });
    await becomeSignedIn(tester);
    await loadWishlist(tester);
    expect(wishlistBloc.state, isA<WishlistLoadFailure>());
    await pumpButton(tester);

    await tester.tap(find.byType(WishlistButton));
    await tester.runAsync(() async {
      await wishlistBloc.stream.firstWhere((state) => state is WishlistReady);
    });
    await tester.pump();

    expect(loads, 2);
    verify(
      () =>
          wishlistRepository.setItem(productId: _productId, isWishlisted: true),
    ).called(1);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
  });

  testWidgets('a mutation failure rolls back and shows one snackbar', (
    tester,
  ) async {
    when(
      () => wishlistRepository.setItem(
        productId: any(named: 'productId'),
        isWishlisted: any(named: 'isWishlisted'),
      ),
    ).thenAnswer((_) async => const Err(NetworkFailure()));
    await becomeSignedIn(tester);
    await loadWishlist(tester);
    await pumpButton(tester, withErrorBinding: true);

    await tester.tap(find.byType(WishlistButton));
    await tester.runAsync(() async {
      await wishlistBloc.stream.firstWhere(
        (state) => state is WishlistReady && state.mutationErrorId > 0,
      );
    });
    await tester.pump();

    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    expect(find.text("Couldn't update your wishlist."), findsOneWidget);
  });

  testWidgets('a failed load retry shows one snackbar and stays tappable', (
    tester,
  ) async {
    when(wishlistRepository.getProductIds)
        .thenAnswer((_) async => const Err(NetworkFailure()));
    await becomeSignedIn(tester);
    await loadWishlist(tester);
    await pumpButton(tester, withErrorBinding: true);

    expect(find.text("Couldn't update your wishlist."), findsNothing);
    await tester.tap(find.byType(WishlistButton));
    await tester.runAsync(() async {
      await wishlistBloc.stream.firstWhere(
        (state) => state is WishlistLoadFailure && state.errorId > 1,
      );
    });
    await tester.pump();

    expect(find.text("Couldn't update your wishlist."), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    await tester.tap(find.byType(WishlistButton));
    await tester.pump();
    verify(wishlistRepository.getProductIds).called(greaterThan(2));
  });
}
