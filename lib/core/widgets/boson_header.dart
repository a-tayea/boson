import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:flutter/material.dart';

/// Back arrow with an optional title next to it and an optional trailing
/// widget.
class BosonBackBar extends StatelessWidget {
  /// Creates the bar. A null [onBack] disables the arrow.
  const BosonBackBar({
    required this.tooltip,
    required this.onBack,
    this.title,
    this.trailing,
    super.key,
  });

  /// Says where the arrow leads.
  final String tooltip;

  /// Leaves the page.
  final VoidCallback? onBack;

  /// Short page name.
  final String? title;

  /// Sits at the end of the bar.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        BosonSpacing.sm,
        BosonSpacing.xs,
        BosonSpacing.pageMargin,
        BosonSpacing.xs,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: tooltip,
            onPressed: onBack,
            icon: const BackButtonIcon(),
          ),
          const SizedBox(width: BosonSpacing.xs),
          Expanded(
            child: Text(
              title ?? '',
              style: type.titleLg.copyWith(color: scheme.onSurface),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// The large light title that opens a page.
class BosonPageTitle extends StatelessWidget {
  /// Creates the title. [detail] sits on the same baseline, in small type.
  const BosonPageTitle(this.title, {this.detail, super.key});

  /// Page name.
  final String title;

  /// Short addition, such as an item count.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Text(
      title,
      style: type.displayLg.copyWith(color: scheme.onSurface),
    );
    final note = detail;
    if (note == null) {
      return text;
    }
    return Wrap(
      spacing: BosonSpacing.md,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        text,
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 9),
          child: Text(
            note,
            style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
