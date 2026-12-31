import 'package:boson/core/theme/boson_system_bars.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/presentation/sign_out_reset.dart';
import 'package:boson/features/cart/presentation/cart_auth_binding.dart';
import 'package:boson/features/profile/presentation/profile_auth_binding.dart';
import 'package:boson/features/wishlist/presentation/wishlist_auth_binding.dart';
import 'package:boson/features/wishlist/presentation/wishlist_error_binding.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Light theme and English localizations around [router].
///
/// [onSignedOut] sits above the navigator so a route change cannot drop it.
class BosonApp extends StatelessWidget {
  /// Creates the app. [router] is created once in bootstrap.
  const BosonApp({required this.router, required this.onSignedOut, super.key});

  /// Created once in bootstrap and kept for the process lifetime.
  final GoRouter router;

  /// Clears user-scoped blocs.
  final VoidCallback onSignedOut;

  @override
  Widget build(BuildContext context) {
    return SignOutResetListener(
      onSignedOut: onSignedOut,
      child: CartAuthBinding(
        child: ProfileAuthBinding(
          child: WishlistAuthBinding(
            child: MaterialApp.router(
              theme: bosonTheme,
              themeMode: ThemeMode.light,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              onGenerateTitle: (context) =>
                  AppLocalizations.of(context).appTitle,
              routerConfig: router,
              builder: (context, child) {
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: bosonSystemBars,
                  child: SkeletonizerConfig(
                    data: bosonSkeleton,
                    child: WishlistErrorBinding(
                      child: child ?? const SizedBox.shrink(),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
