import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Error container for a cart mutation or a failed refresh.
///
/// [onRetry] is set only while the cart is waiting to reconcile. A dropped
/// mutation has no retry.
class CartFailureBanner extends StatelessWidget {
  /// Creates a banner. [onRetry] reloads the cart.
  const CartFailureBanner({required this.message, this.onRetry, super.key});

  /// What went wrong.
  final String message;

  /// Runs `get_cart` again. Omitted when the failed action was dropped.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    final retry = onRetry;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: const BorderRadius.all(Radius.circular(BosonRadii.md)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(BosonSpacing.md),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Icon(Icons.error_outline, color: scheme.error),
              ),
              const SizedBox(width: BosonSpacing.sm),
              Expanded(
                child: Text(
                  message,
                  style: type.bodySm.copyWith(color: scheme.onErrorContainer),
                ),
              ),
              if (retry != null)
                TextButton(onPressed: retry, child: Text(l10n.retry)),
            ],
          ),
        ),
      ),
    );
  }
}
