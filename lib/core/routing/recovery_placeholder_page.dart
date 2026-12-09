import 'package:boson/core/routing/placeholder_page.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';

/// Stand-in for the new-password screen.
///
/// Sign-out stays on the route's `onExit`. This page only makes Android deliver
/// system Back for the root route, then forwards that gesture into `onExit`.
/// A route removal that already popped (`didPop`) is left alone, so a
/// successful password update is not signed out from here.
class RecoveryPlaceholderPage extends StatelessWidget {
  /// Creates the recovery placeholder.
  const RecoveryPlaceholderPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) {
        if (didPop) {
          return;
        }
        Navigator.of(context).pop();
      },
      child: PlaceholderPage(title: AppLocalizations.of(context).appTitle),
    );
  }
}
