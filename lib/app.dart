import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Light theme and English localizations around [router].
class BosonApp extends StatelessWidget {
  const BosonApp({required this.router, super.key});

  /// Created once in bootstrap and kept for the process lifetime.
  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      theme: bosonTheme,
      themeMode: ThemeMode.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      routerConfig: router,
    );
  }
}
