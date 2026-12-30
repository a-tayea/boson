import 'package:boson/core/widgets/boson_feedback.dart';
import 'package:boson/core/widgets/boson_glyph.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Friendly sink for a path the router cannot match.
///
/// Built from core theme tokens only. The callback route stays a separate
/// empty sink and never lands here.
class UnknownRoutePage extends StatelessWidget {
  /// Creates the unknown-route screen.
  const UnknownRoutePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: BosonFeedback(
              glyph: BosonGlyphs.search,
              title: l10n.pageNotFound,
              actionLabel: l10n.backToHome,
              onAction: () => context.go('/'),
            ),
          ),
        ),
      ),
    );
  }
}
