import 'package:boson/core/theme/boson_colors.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// The app name with the particle inside its first O.
///
/// A logo, so it keeps its size and direction in every locale.
class BosonWordmark extends StatelessWidget {
  /// Creates the wordmark at [fontSize].
  const BosonWordmark({
    required this.fontSize,
    this.color,
    this.particleColor = BosonColors.secondary,
    this.centered = false,
    super.key,
  });

  /// Letter size.
  final double fontSize;

  /// Letter color. Defaults to the primary color.
  final Color? color;

  /// Particle color.
  final Color particleColor;

  /// Balances the tracking after the last letter, so the word looks centered.
  final bool centered;

  /// Cap height of Alexandria as a share of the font size.
  static const _capHeight = 0.7;

  @override
  Widget build(BuildContext context) {
    final name = AppLocalizations.of(context).appTitle;
    final tracking = fontSize * 0.2;
    final style = TextStyle(
      fontFamily: BosonFonts.display,
      fontSize: fontSize,
      fontWeight: FontWeight.w500,
      height: 1.25,
      letterSpacing: tracking,
      color: color ?? Theme.of(context).colorScheme.primary,
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.only(left: centered ? tracking : 0),
        child: CustomPaint(
          foregroundPainter: _ParticlePainter(
            center: _particleCenter(name, style, tracking),
            radius: fontSize * 0.11,
            color: particleColor,
          ),
          child: Text(
            name,
            maxLines: 1,
            softWrap: false,
            textScaler: TextScaler.noScaling,
            style: style,
          ),
        ),
      ),
    );
  }

  Offset? _particleCenter(String name, TextStyle style, double tracking) {
    final index = name.toUpperCase().indexOf('O');
    if (index < 0) {
      return null;
    }
    final painter = TextPainter(
      text: TextSpan(text: name, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final boxes = painter.getBoxesForSelection(
      TextSelection(baseOffset: index, extentOffset: index + 1),
    );
    final baseline = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    painter.dispose();
    if (boxes.isEmpty) {
      return null;
    }
    final letter = boxes.first.toRect();
    return Offset(
      letter.left + (letter.width - tracking) / 2,
      baseline - fontSize * _capHeight / 2,
    );
  }
}

class _ParticlePainter extends CustomPainter {
  const _ParticlePainter({
    required this.center,
    required this.radius,
    required this.color,
  });

  final Offset? center;
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = this.center;
    if (center != null) {
      canvas.drawCircle(center, radius, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter oldDelegate) {
    return oldDelegate.center != center ||
        oldDelegate.radius != radius ||
        oldDelegate.color != color;
  }
}
