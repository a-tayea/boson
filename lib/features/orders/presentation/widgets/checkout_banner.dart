import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:flutter/material.dart';

/// Tonal notice used for stock, price, and uncertain-place states.
class CheckoutBanner extends StatelessWidget {
  /// Creates a banner. [background] and [foreground] come from the theme.
  const CheckoutBanner({
    required this.title,
    required this.body,
    required this.background,
    required this.foreground,
    super.key,
  });

  /// Short heading.
  final String title;

  /// What the shopper should do next.
  final String body;

  /// Container color.
  final Color background;

  /// Text color on [background].
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: const BorderRadius.all(Radius.circular(12)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(BosonSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: type.labelMd.copyWith(color: foreground)),
              const SizedBox(height: BosonSpacing.xs),
              Text(body, style: type.bodySm.copyWith(color: foreground)),
            ],
          ),
        ),
      ),
    );
  }
}
