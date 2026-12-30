import 'package:boson/core/widgets/boson_feedback.dart';
import 'package:boson/core/widgets/boson_glyph.dart';
import 'package:flutter/material.dart';

/// Centered catalog message, with one action when the screen can recover.
class CatalogFeedback extends StatelessWidget {
  /// Creates a message. [actionLabel] and [onAction] are shown together.
  const CatalogFeedback({
    required this.title,
    this.glyph = BosonGlyphs.parcel,
    this.body,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  /// Heading.
  final String title;

  /// Drawing above [title].
  final BosonGlyphs glyph;

  /// Optional line under [title].
  final String? body;

  /// Button label. Omitted when there is no action.
  final String? actionLabel;

  /// Button action.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final message = BosonFeedback(
      glyph: glyph,
      title: title,
      body: body,
      actionLabel: actionLabel,
      onAction: onAction,
    );
    // A refreshable page already scrolls. Its pull must not land here.
    final insideScrollView = Scrollable.maybeOf(context) != null;
    return Center(
      child: insideScrollView ? message : SingleChildScrollView(child: message),
    );
  }
}
