import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Notice for a cart error, sync, or merge adjustment.
///
/// [onRetry] is set for reconciliation, persist, merge, and leftover-clear
/// recovery. A dropped signed-in mutation has no retry. [isError] is false
/// for syncing and the adjustment notice.
class CartFailureBanner extends StatelessWidget {
  /// Creates a banner. [onRetry] runs the cart Retry event.
  const CartFailureBanner({
    required this.message,
    this.supporting,
    this.onRetry,
    this.isError = true,
    super.key,
  });

  /// What went wrong, or the syncing / adjustment sentence.
  final String message;

  /// Optional second sentence.
  final String? supporting;

  /// Runs `CartRetryRequested`. Omitted when Retry cannot recover.
  final VoidCallback? onRetry;

  /// False for a non-error notice.
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    final retry = onRetry;
    final supportingText = supporting;
    final background = isError
        ? scheme.errorContainer
        : scheme.secondaryContainer;
    final foreground = isError
        ? scheme.onErrorContainer
        : scheme.onSecondaryContainer;
    final iconColor = isError ? scheme.error : scheme.secondary;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: const BorderRadius.all(Radius.circular(BosonRadii.md)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(BosonSpacing.md),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Icon(
                  isError ? Icons.error_outline : Icons.sync,
                  color: iconColor,
                ),
              ),
              const SizedBox(width: BosonSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message,
                      style: type.bodySm.copyWith(color: foreground),
                    ),
                    if (supportingText != null)
                      Text(
                        supportingText,
                        style: type.bodySm.copyWith(color: foreground),
                      ),
                  ],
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
