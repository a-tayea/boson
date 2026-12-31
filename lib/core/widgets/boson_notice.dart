import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_status_colors.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:flutter/material.dart';

/// What a [BosonNotice] is about.
enum BosonNoticeKind {
  /// Something failed.
  error,

  /// Something needs a look before going on.
  warning,

  /// Something is under way.
  info,
}

/// A tonal message inside a page, with an optional heading and action.
class BosonNotice extends StatelessWidget {
  /// Creates a notice.
  const BosonNotice({
    required this.kind,
    required this.message,
    this.title,
    this.actionLabel,
    this.onAction,
    this.liveRegion = false,
    super.key,
  });

  /// Sets the color and the icon.
  final BosonNoticeKind kind;

  /// Optional heading.
  final String? title;

  /// What happened, or what to do next.
  final String message;

  /// Button label. Shown together with [onAction].
  final String? actionLabel;

  /// Runs the action.
  final VoidCallback? onAction;

  /// Announces the notice when it appears.
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = BosonStatusColors.of(context);
    final type = BosonTypeScale.of(context);
    final (background, accent, icon) = switch (kind) {
      BosonNoticeKind.error => (
        scheme.errorContainer,
        scheme.error,
        Icons.error_outline,
      ),
      BosonNoticeKind.warning => (
        status.warningContainer,
        status.warning,
        Icons.error_outline,
      ),
      BosonNoticeKind.info => (status.infoContainer, status.info, Icons.sync),
    };
    final heading = title;
    final label = actionLabel;
    final action = onAction;
    final body = type.bodySm.copyWith(color: scheme.onSurface);
    return Semantics(
      liveRegion: liveRegion,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(BosonRadii.control),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: BosonSpacing.lg,
            end: BosonSpacing.sm,
          ),
          child: Row(
            crossAxisAlignment: heading == null
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(vertical: 13),
                child: ExcludeSemantics(
                  child: Icon(icon, size: 22, color: accent),
                ),
              ),
              const SizedBox(width: BosonSpacing.md),
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(vertical: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (heading != null)
                        Text(
                          heading,
                          style: body.copyWith(fontWeight: FontWeight.w600),
                        ),
                      Text(message, style: body),
                    ],
                  ),
                ),
              ),
              if (label != null && action != null)
                TextButton(
                  onPressed: action,
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.onSurface,
                  ),
                  child: Text(label),
                )
              else
                const SizedBox(width: BosonSpacing.sm),
            ],
          ),
        ),
      ),
    );
  }
}
