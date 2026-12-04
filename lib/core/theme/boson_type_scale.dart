import 'package:flutter/material.dart';

import 'boson_colors.dart';

/// Bundled families. The names match the `pubspec.yaml` font declarations.
abstract final class BosonFonts {
  static const display = 'Red Hat Display';
  static const body = 'Commissioner';
  static const mono = 'Reddit Mono';
}

const _tabularFigures = [FontFeature.tabularFigures()];

/// Documented type roles. Material text roles are mapped from these by the
/// app theme.
final class BosonTypeScale extends ThemeExtension<BosonTypeScale> {
  const BosonTypeScale({
    required this.displayLg,
    required this.displayLgMobile,
    required this.headlineLg,
    required this.headlineMd,
    required this.headlineSm,
    required this.titleLg,
    required this.titleMd,
    required this.titleSm,
    required this.bodyLg,
    required this.bodyMd,
    required this.bodySm,
    required this.labelLg,
    required this.labelMd,
    required this.labelSm,
    required this.monoMd,
    required this.monoSm,
    required this.caption,
    required this.priceLg,
    required this.priceMd,
    required this.priceSm,
  });

  factory BosonTypeScale.light() {
    return BosonTypeScale(
      displayLg: _text(
        family: BosonFonts.display,
        fontSize: 36,
        fontWeight: FontWeight.w600,
        lineHeight: 44,
        letterSpacing: -0.5,
      ),
      displayLgMobile: _text(
        family: BosonFonts.display,
        fontSize: 30,
        fontWeight: FontWeight.w600,
        lineHeight: 38,
        letterSpacing: -0.25,
      ),
      headlineLg: _text(
        family: BosonFonts.display,
        fontSize: 28,
        fontWeight: FontWeight.w600,
        lineHeight: 36,
        letterSpacing: -0.2,
      ),
      headlineMd: _text(
        family: BosonFonts.display,
        fontSize: 24,
        fontWeight: FontWeight.w600,
        lineHeight: 32,
        letterSpacing: -0.15,
      ),
      headlineSm: _text(
        family: BosonFonts.display,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        lineHeight: 28,
        letterSpacing: 0,
      ),
      titleLg: _text(
        family: BosonFonts.body,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        lineHeight: 24,
        letterSpacing: 0,
      ),
      titleMd: _text(
        family: BosonFonts.body,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        lineHeight: 22,
        letterSpacing: 0.1,
      ),
      titleSm: _text(
        family: BosonFonts.body,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        lineHeight: 20,
        letterSpacing: 0.1,
      ),
      bodyLg: _text(
        family: BosonFonts.body,
        fontSize: 16,
        fontWeight: FontWeight.w400,
        lineHeight: 24,
        letterSpacing: 0.15,
      ),
      bodyMd: _text(
        family: BosonFonts.body,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        lineHeight: 20,
        letterSpacing: 0.2,
      ),
      bodySm: _text(
        family: BosonFonts.body,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        lineHeight: 18,
        letterSpacing: 0.25,
      ),
      labelLg: _text(
        family: BosonFonts.body,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        lineHeight: 20,
        letterSpacing: 0.1,
      ),
      labelMd: _text(
        family: BosonFonts.body,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        lineHeight: 16,
        letterSpacing: 0.3,
      ),
      labelSm: _text(
        family: BosonFonts.body,
        fontSize: 11,
        fontWeight: FontWeight.w500,
        lineHeight: 16,
        letterSpacing: 0.4,
      ),
      monoMd: _text(
        family: BosonFonts.mono,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        lineHeight: 20,
        letterSpacing: 0,
        fontFeatures: _tabularFigures,
      ),
      monoSm: _text(
        family: BosonFonts.mono,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        lineHeight: 16,
        letterSpacing: 0.2,
        fontFeatures: _tabularFigures,
      ),
      caption: _text(
        family: BosonFonts.body,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        lineHeight: 16,
        letterSpacing: 0.3,
      ),
      priceLg: _text(
        family: BosonFonts.mono,
        fontSize: 24,
        fontWeight: FontWeight.w600,
        lineHeight: 30,
        letterSpacing: -0.25,
        fontFeatures: _tabularFigures,
      ),
      priceMd: _text(
        family: BosonFonts.mono,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        lineHeight: 22,
        letterSpacing: 0,
        fontFeatures: _tabularFigures,
      ),
      priceSm: _text(
        family: BosonFonts.mono,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        lineHeight: 20,
        letterSpacing: 0,
        fontFeatures: _tabularFigures,
      ),
    );
  }

  final TextStyle displayLg;
  final TextStyle displayLgMobile;
  final TextStyle headlineLg;
  final TextStyle headlineMd;
  final TextStyle headlineSm;
  final TextStyle titleLg;
  final TextStyle titleMd;
  final TextStyle titleSm;
  final TextStyle bodyLg;
  final TextStyle bodyMd;
  final TextStyle bodySm;
  final TextStyle labelLg;
  final TextStyle labelMd;
  final TextStyle labelSm;
  final TextStyle monoMd;
  final TextStyle monoSm;
  final TextStyle caption;
  final TextStyle priceLg;
  final TextStyle priceMd;
  final TextStyle priceSm;

  static BosonTypeScale of(BuildContext context) {
    final scale = Theme.of(context).extension<BosonTypeScale>();
    if (scale == null) {
      throw StateError('BosonTypeScale is missing from ThemeData.');
    }
    return scale;
  }

  @override
  BosonTypeScale copyWith({
    TextStyle? displayLg,
    TextStyle? displayLgMobile,
    TextStyle? headlineLg,
    TextStyle? headlineMd,
    TextStyle? headlineSm,
    TextStyle? titleLg,
    TextStyle? titleMd,
    TextStyle? titleSm,
    TextStyle? bodyLg,
    TextStyle? bodyMd,
    TextStyle? bodySm,
    TextStyle? labelLg,
    TextStyle? labelMd,
    TextStyle? labelSm,
    TextStyle? monoMd,
    TextStyle? monoSm,
    TextStyle? caption,
    TextStyle? priceLg,
    TextStyle? priceMd,
    TextStyle? priceSm,
  }) {
    return BosonTypeScale(
      displayLg: displayLg ?? this.displayLg,
      displayLgMobile: displayLgMobile ?? this.displayLgMobile,
      headlineLg: headlineLg ?? this.headlineLg,
      headlineMd: headlineMd ?? this.headlineMd,
      headlineSm: headlineSm ?? this.headlineSm,
      titleLg: titleLg ?? this.titleLg,
      titleMd: titleMd ?? this.titleMd,
      titleSm: titleSm ?? this.titleSm,
      bodyLg: bodyLg ?? this.bodyLg,
      bodyMd: bodyMd ?? this.bodyMd,
      bodySm: bodySm ?? this.bodySm,
      labelLg: labelLg ?? this.labelLg,
      labelMd: labelMd ?? this.labelMd,
      labelSm: labelSm ?? this.labelSm,
      monoMd: monoMd ?? this.monoMd,
      monoSm: monoSm ?? this.monoSm,
      caption: caption ?? this.caption,
      priceLg: priceLg ?? this.priceLg,
      priceMd: priceMd ?? this.priceMd,
      priceSm: priceSm ?? this.priceSm,
    );
  }

  @override
  BosonTypeScale lerp(ThemeExtension<BosonTypeScale>? other, double t) {
    if (other is! BosonTypeScale) {
      return this;
    }
    TextStyle mix(TextStyle start, TextStyle end) {
      return TextStyle.lerp(start, end, t) ?? start;
    }

    return BosonTypeScale(
      displayLg: mix(displayLg, other.displayLg),
      displayLgMobile: mix(displayLgMobile, other.displayLgMobile),
      headlineLg: mix(headlineLg, other.headlineLg),
      headlineMd: mix(headlineMd, other.headlineMd),
      headlineSm: mix(headlineSm, other.headlineSm),
      titleLg: mix(titleLg, other.titleLg),
      titleMd: mix(titleMd, other.titleMd),
      titleSm: mix(titleSm, other.titleSm),
      bodyLg: mix(bodyLg, other.bodyLg),
      bodyMd: mix(bodyMd, other.bodyMd),
      bodySm: mix(bodySm, other.bodySm),
      labelLg: mix(labelLg, other.labelLg),
      labelMd: mix(labelMd, other.labelMd),
      labelSm: mix(labelSm, other.labelSm),
      monoMd: mix(monoMd, other.monoMd),
      monoSm: mix(monoSm, other.monoSm),
      caption: mix(caption, other.caption),
      priceLg: mix(priceLg, other.priceLg),
      priceMd: mix(priceMd, other.priceMd),
      priceSm: mix(priceSm, other.priceSm),
    );
  }
}

TextStyle _text({
  required String family,
  required double fontSize,
  required FontWeight fontWeight,
  required double lineHeight,
  required double letterSpacing,
  List<FontFeature>? fontFeatures,
}) {
  return TextStyle(
    fontFamily: family,
    fontSize: fontSize,
    fontWeight: fontWeight,
    height: lineHeight / fontSize,
    letterSpacing: letterSpacing,
    color: BosonColors.onSurface,
    fontFeatures: fontFeatures,
  );
}
