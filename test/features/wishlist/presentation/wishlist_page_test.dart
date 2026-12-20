import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:boson/features/wishlist/domain/use_cases/wishlist_use_cases.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_bloc.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_event.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_state.dart';
import 'package:boson/features/wishlist/presentation/pages/wishlist_page.dart';
import 'package:boson/features/wishlist/presentation/widgets/wishlist_skeleton.dart';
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
const _phoneId = 'a2000000-0000-4000-8000-000000000001';
const _tabletId = 'a2000000-0000-4000-8000-000000000002';
const _phoneName = 'Galaxy Phone';
const _tabletName = 'Galaxy Tab';

ProductListing _listing({
  required String id,
  required String name,
  required int minPricePiasters,
}) {
  return ProductListing(
    id: id,
    categoryId: 'a1000000-0000-4000-8000-000000000001',
    name: name,
    description: null,
    createdAt: DateTime.utc(2026, 6, 17),
    rating: const ProductRating(average: null, count: 0),
    minPricePiasters: minPricePiasters,
    inStock: true,
    thumbnailPath: null,
  );
}

final _phone = _listing(
  id: _phoneId,
  name: _phoneName,
  minPricePiasters: 4899000,
);
final _tablet = _listing(
  id: _tabletId,
  name: _tabletName,
  minPricePiasters: 1999000,
);

void main() {
  late _MockAuthRepository authRepository;
  late _MockWishlistRepository wishlistRepository;
  late _MockCatalogRepository catalogRepository;
  late StreamController<AuthChange> authChanges;
  late AuthBloc authBloc;
  late WishlistBloc wishlistBloc;

  setUpAll(() {
    registerFallbackValue(<String>[]);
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

  Future<void> becomeSignedIn(WidgetTester tester) async {
    when(authRepository.getCurrentUser).thenAnswer((_) => const Ok(_user));
    authBloc.add(const BootstrapTimedOut());
    await settleAuth(tester);
    expect(authBloc.state, const Authenticated(_user));
  }

  Future<void> waitUntil(WidgetTester tester, bool Function() isDone) {
    return tester.runAsync(() async {
      final deadline = DateTime.now().add(const Duration(seconds: 2));
      while (!isDone()) {
        if (DateTime.now().isAfter(deadline)) {
          fail('Timed out waiting for wishlist state ${wishlistBloc.state}');
        }
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
  }

  Future<void> loadIds(WidgetTester tester) async {
    wishlistBloc.add(const WishlistLoadRequested());
    await waitUntil(tester, () {
      final state = wishlistBloc.state;
      return state is WishlistReady || state is WishlistLoadFailure;
    });
  }

  Future<void> waitForList(WidgetTester tester) {
    return waitUntil(tester, () {
      final state = wishlistBloc.state;
      return state is WishlistLoadFailure ||
          (state is WishlistReady &&
              (state.listStatus == WishlistListStatus.ready ||
                  state.listStatus == WishlistListStatus.failure));
    });
  }

  Future<GoRouter> pumpWishlist(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/wishlist',
      routes: [
        GoRoute(path: '/', builder: (context, state) => const Text('Home')),
        GoRoute(
          path: '/profile',
          builder: (context, state) => const Text('Profile'),
        ),
        GoRoute(
          path: '/wishlist',
          builder: (context, state) => const WishlistPage(),
        ),
        GoRoute(
          path: '/product/:id',
          builder: (context, state) {
            return Text('Product ${state.pathParameters['id']}');
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      RepositoryProvider<CatalogImageUrls>.value(
        value: const CatalogImageUrls('https://example.supabase.co'),
        child: BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: BlocProvider<WishlistBloc>.value(
            value: wishlistBloc,
            child: MaterialApp.router(
              theme: bosonTheme,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: router,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    return router;
  }

  testWidgets('the first list load shows a skeleton', (tester) async {
    final ids = Completer<Result<List<String>>>();
    when(wishlistRepository.getProductIds).thenAnswer((_) => ids.future);
    await becomeSignedIn(tester);
    wishlistBloc.add(const WishlistLoadRequested());
    await pumpWishlist(tester);

    expect(find.byType(WishlistSkeleton), findsOneWidget);
    expect(find.text('Wishlist'), findsOneWidget);

    when(wishlistRepository.getProductIds)
        .thenAnswer((_) async => const Ok(<String>[]));
    ids.complete(const Ok(<String>[]));
    await waitForList(tester);
    await tester.pump();

    expect(find.byType(WishlistSkeleton), findsNothing);
    expect(find.text('Your wishlist is empty'), findsOneWidget);
  });

  testWidgets('a list failure shows Retry and recovers', (tester) async {
    when(wishlistRepository.getProductIds)
        .thenAnswer((_) async => const Ok([_phoneId]));
    when(() => catalogRepository.getListingsByIds(any()))
        .thenAnswer((_) async => const Err(NetworkFailure()));
    await becomeSignedIn(tester);
    await loadIds(tester);
    await pumpWishlist(tester);
    await waitForList(tester);
    await tester.pump();

    expect(find.text('Could not load your wishlist'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    when(() => catalogRepository.getListingsByIds(any()))
        .thenAnswer((_) async => Ok([_phone]));
    await tester.tap(find.text('Retry'));
    await waitForList(tester);
    await tester.pump();

    expect(find.text(_phoneName), findsOneWidget);
    expect(find.text('Could not load your wishlist'), findsNothing);
  });

  testWidgets('an empty wishlist offers Explore catalog', (tester) async {
    await becomeSignedIn(tester);
    await loadIds(tester);
    final router = await pumpWishlist(tester);
    await waitForList(tester);
    await tester.pump();

    expect(find.text('Your wishlist is empty'), findsOneWidget);
    expect(
      find.text("Save products you'd like to revisit later."),
      findsOneWidget,
    );
    expect(find.text('Explore catalog'), findsOneWidget);

    await tester.tap(find.text('Explore catalog'));
    await tester.pump();
    await tester.pump();

    expect(router.state.uri.path, '/');
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('saved products keep newest-first order', (tester) async {
    when(wishlistRepository.getProductIds)
        .thenAnswer((_) async => const Ok([_tabletId, _phoneId]));
    when(() => catalogRepository.getListingsByIds(any()))
        .thenAnswer((_) async => Ok([_phone, _tablet]));
    await becomeSignedIn(tester);
    await loadIds(tester);
    await pumpWishlist(tester);
    await waitForList(tester);
    await tester.pump();

    expect(find.text(_tabletName), findsOneWidget);
    expect(find.text(_phoneName), findsOneWidget);
    expect(find.text('View product'), findsNWidgets(2));
    expect(find.text('Add to cart'), findsNothing);
    expect(
      tester.getTopLeft(find.text(_tabletName)).dx,
      lessThan(tester.getTopLeft(find.text(_phoneName)).dx),
    );
  });

  testWidgets('View product opens details and does not add to cart', (
    tester,
  ) async {
    when(wishlistRepository.getProductIds)
        .thenAnswer((_) async => const Ok([_phoneId]));
    when(() => catalogRepository.getListingsByIds(any()))
        .thenAnswer((_) async => Ok([_phone]));
    await becomeSignedIn(tester);
    await loadIds(tester);
    final router = await pumpWishlist(tester);
    await waitForList(tester);
    await tester.pump();

    await tester.tap(find.text('View product'));
    await tester.pump();
    await tester.pump();

    expect(router.state.uri.path, '/product/$_phoneId');
    expect(find.text('Product $_phoneId'), findsOneWidget);
    expect(find.text('Add to cart'), findsNothing);
  });

  testWidgets('removing the last visible product shows the empty state', (
    tester,
  ) async {
    when(wishlistRepository.getProductIds)
        .thenAnswer((_) async => const Ok([_phoneId]));
    when(() => catalogRepository.getListingsByIds(any()))
        .thenAnswer((_) async => Ok([_phone]));
    await becomeSignedIn(tester);
    await loadIds(tester);
    await pumpWishlist(tester);
    await waitForList(tester);
    await tester.pump();

    expect(find.text(_phoneName), findsOneWidget);

    await tester.tap(find.byTooltip('Remove $_phoneName from wishlist'));
    await waitUntil(tester, () {
      final state = wishlistBloc.state;
      return state is WishlistReady && state.displayedProducts.isEmpty;
    });
    await tester.pump();

    expect(find.text('Your wishlist is empty'), findsOneWidget);
    expect(find.text(_phoneName), findsNothing);
  });
}
