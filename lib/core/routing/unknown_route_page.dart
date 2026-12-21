import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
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
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(BosonSpacing.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  shape: BoxShape.circle,
                ),
                child: SizedBox.square(
                  dimension: 56,
                  child: Icon(
                    Icons.search_off,
                    size: 28,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: BosonSpacing.lg),
              Text(
                l10n.pageNotFound,
                textAlign: TextAlign.center,
                style: type.headlineSm.copyWith(color: scheme.onSurface),
              ),
              const SizedBox(height: BosonSpacing.lg),
              FilledButton(
                onPressed: () => context.go('/'),
                child: Text(l10n.backToHome),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
