import 'package:boson/core/theme/boson_colors.dart';
import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/widgets/boson_glyph.dart';
import 'package:boson/core/widgets/boson_orbit.dart';
import 'package:flutter/material.dart';

/// Empty and error states: an orbit around a line drawing, a title, and at
/// most one button.
///
/// [BosonGlyphs.alert] breaks the ring and turns the particle red.
class BosonFeedback extends StatelessWidget {
  /// Creates a state message.
  const BosonFeedback({
    required this.glyph,
    required this.title,
    this.body,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  /// Drawing in the middle of the ring.
  final BosonGlyphs glyph;

  /// What the shopper is looking at.
  final String title;

  /// Optional next step.
  final String? body;

  /// Button label. Shown together with [onAction].
  final String? actionLabel;

  /// Runs the button.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final failed = glyph == BosonGlyphs.alert;
    final text = body;
    final label = actionLabel;
    final action = onAction;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        BosonSpacing.xxl,
        BosonSpacing.xl,
        BosonSpacing.xxl,
        BosonSpacing.xxl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BosonOrbit(
            size: 112,
            angle: failed ? -50 : 60,
            dashed: failed,
            particleColor: failed ? scheme.error : BosonColors.secondary,
            child: BosonGlyph(glyph),
          ),
          const SizedBox(height: 28),
          Text(
            title,
            textAlign: TextAlign.center,
            style: type.headlineMd.copyWith(color: scheme.onSurface),
          ),
          if (text != null) ...[
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 290),
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          ],
          if (label != null && action != null) ...[
            const SizedBox(height: 28),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: action, child: Text(label)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
