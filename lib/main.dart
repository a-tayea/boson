import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: bosonTheme,
      themeMode: ThemeMode.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const _PlaceholderPage(),
    );
  }
}

class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.pageMargin),
        child: Align(
          alignment: AlignmentDirectional.center,
          child: Text(AppLocalizations.of(context).appTitle),
        ),
      ),
    );
  }
}
