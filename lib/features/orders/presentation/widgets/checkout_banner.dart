import 'package:boson/core/widgets/boson_notice.dart';
import 'package:flutter/material.dart';

/// Tonal notice used for stock, price, and uncertain-place states.
class CheckoutBanner extends StatelessWidget {
  /// Creates a banner.
  const CheckoutBanner({
    required this.title,
    required this.body,
    required this.kind,
    super.key,
  });

  /// Short heading.
  final String title;

  /// What the shopper should do next.
  final String body;

  /// Sets the color and the icon.
  final BosonNoticeKind kind;

  @override
  Widget build(BuildContext context) {
    return BosonNotice(
      kind: kind,
      title: title,
      message: body,
      liveRegion: true,
    );
  }
}
