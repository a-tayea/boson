import 'package:boson/core/widgets/boson_notice.dart';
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
    final detail = supporting;
    return BosonNotice(
      kind: isError ? BosonNoticeKind.error : BosonNoticeKind.info,
      title: detail == null ? null : message,
      message: detail ?? message,
      actionLabel: AppLocalizations.of(context).retry,
      onAction: onRetry,
      liveRegion: true,
    );
  }
}
