import 'dart:async';

import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/widgets/product_card.dart';
import 'package:boson/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:boson/features/wishlist/domain/use_cases/wishlist_use_cases.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_bloc.dart';
import 'package:boson/features/wishlist/presentation/widgets/wishlist_button.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockWishlistRepository extends Mock implements WishlistRepository {}

class _MockCatalogRepository extends Mock implements CatalogRepository {}

const _productId = 'a2000000-0000-4000-8000-000000000001';
const _productName = 'Galaxy S24 Ultra 5G';

final _listing = ProductListing(
  id: _productId,
  categoryId: 'a1000000-0000-4000-8000-000000000001',
  name: _productName,
  description: 'Titanium flagship.',
  createdAt: DateTime.utc(2026, 6, 17, 17),
  rating: const ProductRating(average: 4.8, count: 128),
  minPricePiasters: 4899000,
  inStock: true,
  thumbnailPath: null,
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

  Future<void> pumpCard(
    WidgetTester tester, {
    required VoidCallback onOpen,
  }) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: BlocProvider<WishlistBloc>.value(
          value: wishlistBloc,
          child: MaterialApp(
            theme: bosonTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ProductCard(
                listing: _listing,
                imageUrl: null,
                onOpen: onOpen,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('the card shows a wishlist heart', (tester) async {
    await pumpCard(tester, onOpen: () {});

    expect(find.byType(WishlistButton), findsOneWidget);
    expect(find.text(_productName), findsOneWidget);
  });

  testWidgets('tapping the card body opens the product', (tester) async {
    var opened = 0;
    await pumpCard(tester, onOpen: () => opened += 1);

    await tester.tap(find.text(_productName));
    await tester.pump();

    expect(opened, 1);
  });

  testWidgets('tapping the heart does not open the product', (tester) async {
    var opened = 0;
    await pumpCard(tester, onOpen: () => opened += 1);

    await tester.tap(find.byType(WishlistButton));
    await tester.pump();

    expect(opened, 0);
  });
}
