import 'dart:ui';

import 'package:boson/app.dart';
import 'package:boson/core/config/app_env.dart';
import 'package:boson/core/logging/app_logger.dart';
import 'package:boson/core/routing/app_router.dart';
import 'package:boson/core/routing/auth_router_refresh.dart';
import 'package:boson/core/routing/splash_hold.dart';
import 'package:app_links/app_links.dart';
import 'package:boson/features/auth/data/auth_link_exchange.dart';
import 'package:boson/features/auth/data/datasources/supabase_auth_data_source.dart';
import 'package:boson/features/auth/data/recovery_attempt_store.dart';
import 'package:boson/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/cart/data/datasources/guest_cart_local_data_source.dart';
import 'package:boson/features/cart/data/datasources/guest_cart_preferences.dart';
import 'package:boson/features/cart/data/datasources/supabase_cart_data_source.dart';
import 'package:boson/features/cart/data/repositories/supabase_cart_repository.dart';
import 'package:boson/features/cart/domain/use_cases/cart_use_cases.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/cart/presentation/bloc/cart_event.dart';
import 'package:boson/features/catalog/data/datasources/supabase_catalog_data_source.dart';
import 'package:boson/features/catalog/data/repositories/supabase_catalog_repository.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/bloc/home_product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/bloc/search_product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/orders/data/datasources/supabase_order_data_source.dart';
import 'package:boson/features/orders/data/repositories/supabase_order_repository.dart';
import 'package:boson/features/orders/domain/repositories/order_repository.dart';
import 'package:boson/features/orders/domain/use_cases/order_use_cases.dart';
import 'package:boson/features/orders/presentation/bloc/order_bloc.dart';
import 'package:boson/features/orders/presentation/bloc/order_event.dart';
import 'package:boson/features/profile/data/datasources/supabase_profile_data_source.dart';
import 'package:boson/features/profile/data/repositories/supabase_profile_repository.dart';
import 'package:boson/features/profile/domain/use_cases/profile_use_cases.dart';
import 'package:boson/features/profile/presentation/profile_cubit.dart';
import 'package:boson/features/wishlist/data/datasources/supabase_wishlist_data_source.dart';
import 'package:boson/features/wishlist/data/repositories/supabase_wishlist_repository.dart';
import 'package:boson/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:boson/features/wishlist/domain/use_cases/wishlist_use_cases.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_bloc.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_event.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Builds the Supabase client, the repositories, and starts the app.
///
/// Missing defines throw before initialization. That is a bad build, so it is
/// not turned into an ordinary failure. Supabase is initialized once, with
/// logging disabled.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  final logger = AppLogger();
  FlutterError.onError = (details) {
    logger.logUnhandledFrameworkError(details.exception);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    logger.logUnhandledPlatformError(error);
    return true;
  };

  // Allow-list keeps clear() from touching GoTrue session keys on the
  // same platform store. CartRepository owns this source.
  final guestCartCache = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: <String>{guestCartStorageKey},
    ),
  );
  final guestCartLocalDataSource = GuestCartLocalDataSource(
    SharedPreferencesGuestCartStore(guestCartCache),
  );

  final env = AppEnv.fromDefines();
  final recoveryAttempts = RecoveryAttemptStore(
    SharedPreferencesGotrueAsyncStorage(),
  );
  await Supabase.initialize(
    url: env.supabaseUrl,
    publishableKey: env.supabasePublishableKey,
    debug: false,
    authOptions: FlutterAuthClientOptions(
      // This app exchanges each auth link once. The SDK listener would
      // exchange the same link again.
      detectSessionInUri: false,
      pkceAsyncStorage: recoveryAttempts,
    ),
  );

  final client = Supabase.instance.client;
  // Built after initialize so the in-memory session is already restored.
  final authRepository = SupabaseAuthRepository(
    SupabaseAuthDataSource(client.auth),
    recoveryAttempts,
  );
  final catalogRepository = SupabaseCatalogRepository(
    SupabaseCatalogDataSource(client),
  );
  final getCategories = GetCategories(catalogRepository);
  final getProducts = GetProducts(catalogRepository);
  final homeProductListBloc = HomeProductListBloc(
    getCategories: getCategories,
    getProducts: getProducts,
  );
  final searchProductListBloc = SearchProductListBloc(
    getCategories: getCategories,
    getProducts: getProducts,
  );
  final cartRepository = SupabaseCartRepository(
    SupabaseCartDataSource(client),
    guestCartLocalDataSource,
  );
  final cartBloc = CartBloc(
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
  final profileRepository = SupabaseProfileRepository(
    SupabaseProfileDataSource(client),
  );
  final profileCubit = ProfileCubit(
    getProfile: GetProfile(profileRepository),
    updateProfile: UpdateProfile(profileRepository),
  );
  final orderRepository = SupabaseOrderRepository(
    SupabaseOrderDataSource(client),
  );
  final orderBloc = OrderBloc(
    getCartTotal: GetCartTotal(orderRepository),
    placeOrder: PlaceOrder(orderRepository),
    getOrders: GetOrders(orderRepository),
    getOrderDetails: GetOrderDetails(orderRepository),
    cancelOrder: CancelOrder(orderRepository),
    createIdempotencyKey: () => const Uuid().v4(),
  );
  final wishlistRepository = SupabaseWishlistRepository(
    SupabaseWishlistDataSource(client),
  );
  final wishlistBloc = WishlistBloc(
    getWishlistProductIds: GetWishlistProductIds(wishlistRepository),
    setWishlistItem: SetWishlistItem(wishlistRepository),
    getListingsByIds: GetListingsByIds(catalogRepository),
  );
  final authBloc = AuthBloc(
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
  // After the bloc listens. A cold-start link is delivered on this stream
  // once; a link opened while the app is running arrives on it later.
  AuthLinkExchange(
    links: AppLinks().uriLinkStream,
    exchangeUrl: client.auth.getSessionFromUrl,
    attempts: recoveryAttempts,
  ).start();
  final refresh = AuthRouterRefresh(authBloc.stream);
  final router = buildAppRouter(
    refreshListenable: refresh,
    readAuthState: () => authBloc.state,
    requestSignOut: () => authBloc.add(const SignOutRequested()),
    splashHold: SplashHold(),
  );
  runApp(
    RepositoryProvider<AuthRepository>.value(
      value: authRepository,
      child: BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: RepositoryProvider<SupabaseClient>.value(
          value: client,
          child: RepositoryProvider<CatalogRepository>.value(
            value: catalogRepository,
            child: RepositoryProvider<CatalogImageUrls>.value(
              value: CatalogImageUrls(env.supabaseUrl),
              child: BlocProvider<HomeProductListBloc>.value(
                value: homeProductListBloc,
                child: BlocProvider<SearchProductListBloc>.value(
                  value: searchProductListBloc,
                  // The catalog lists are not user-scoped, so they stay
                  // across sign-out. Cart, orders, profile, and wishlist
                  // reset here. Search stays idle until its screen loads.
                  // Checkout loads when that page opens, not on login.
                  child: BlocProvider<CartBloc>.value(
                    value: cartBloc,
                    child: BlocProvider<ProfileCubit>.value(
                      value: profileCubit,
                      child: RepositoryProvider<OrderRepository>.value(
                        value: orderRepository,
                        child: BlocProvider<OrderBloc>.value(
                          value: orderBloc,
                          child: RepositoryProvider<WishlistRepository>.value(
                            value: wishlistRepository,
                            child: BlocProvider<WishlistBloc>.value(
                              value: wishlistBloc,
                              child: BosonApp(
                                router: router,
                                onSignedOut: () {
                                  cartBloc.add(const CartResetRequested());
                                  profileCubit.reset();
                                  orderBloc.add(const OrderResetRequested());
                                  wishlistBloc.add(
                                    const WishlistResetRequested(),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
