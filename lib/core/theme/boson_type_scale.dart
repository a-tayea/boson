import 'package:flutter/material.dart';

import 'boson_colors.dart';

/// Bundled families. The names match the `pubspec.yaml` font declarations.
abstract final class BosonFonts {
  /// Titles, prices, and buttons. Light when large, medium when small.
  static const display = 'Alexandria';

  /// Everything that is read: names, details, and forms.
  static const body = 'IBM Plex Sans';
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
    required this.figuresMd,
    required this.figuresSm,
    required this.caption,
    required this.priceLg,
    required this.priceMd,
    required this.priceSm,
  });

  factory BosonTypeScale.light() {
    return BosonTypeScale(
      displayLg: _text(
        family: BosonFonts.display,
        fontSize: 42,
        fontWeight: FontWeight.w300,
        lineHeight: 50,
        letterSpacing: -1.05,
      ),
      displayLgMobile: _text(
        family: BosonFonts.display,
        fontSize: 34,
        fontWeight: FontWeight.w300,
        lineHeight: 41,
        letterSpacing: -0.85,
      ),
      headlineLg: _text(
        family: BosonFonts.display,
        fontSize: 30,
        fontWeight: FontWeight.w300,
        lineHeight: 37,
        letterSpacing: -0.75,
      ),
      headlineMd: _text(
        family: BosonFonts.display,
        fontSize: 26,
        fontWeight: FontWeight.w300,
        lineHeight: 34,
        letterSpacing: -0.5,
      ),
      headlineSm: _text(
        family: BosonFonts.display,
        fontSize: 20,
        fontWeight: FontWeight.w400,
        lineHeight: 28,
        letterSpacing: -0.3,
      ),
      titleLg: _text(
        family: BosonFonts.display,
        fontSize: 17,
        fontWeight: FontWeight.w400,
        lineHeight: 24,
        letterSpacing: -0.17,
      ),
      titleMd: _text(
        family: BosonFonts.body,
        fontSize: 16,
        fontWeight: FontWeight.w500,
        lineHeight: 22,
        letterSpacing: 0,
      ),
      titleSm: _text(
        family: BosonFonts.body,
        fontSize: 15,
        fontWeight: FontWeight.w500,
        lineHeight: 20,
        letterSpacing: 0,
      ),
      bodyLg: _text(
        family: BosonFonts.body,
        fontSize: 16,
        fontWeight: FontWeight.w400,
        lineHeight: 24,
        letterSpacing: 0,
      ),
      bodyMd: _text(
        family: BosonFonts.body,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        lineHeight: 23,
        letterSpacing: 0,
      ),
      bodySm: _text(
        family: BosonFonts.body,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        lineHeight: 20,
        letterSpacing: 0,
      ),
      labelLg: _text(
        family: BosonFonts.display,
        fontSize: 15,
        fontWeight: FontWeight.w500,
        lineHeight: 20,
        letterSpacing: 0,
      ),
      labelMd: _text(
        family: BosonFonts.body,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        lineHeight: 20,
        letterSpacing: 0,
      ),
      labelSm: _text(
        family: BosonFonts.body,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        lineHeight: 16,
        letterSpacing: 0,
      ),
      figuresMd: _text(
        family: BosonFonts.body,
        fontSize: 16,
        fontWeight: FontWeight.w400,
        lineHeight: 24,
        letterSpacing: 0,
        fontFeatures: _tabularFigures,
      ),
      figuresSm: _text(
        family: BosonFonts.body,
        fontSize: 15,
        fontWeight: FontWeight.w500,
        lineHeight: 20,
        letterSpacing: 0,
        fontFeatures: _tabularFigures,
      ),
      caption: _text(
        family: BosonFonts.body,
        fontSize: 13,
        fontWeight: FontWeight.w400,
        lineHeight: 19,
        letterSpacing: 0,
      ),
      priceLg: _text(
        family: BosonFonts.display,
        fontSize: 27,
        fontWeight: FontWeight.w500,
        lineHeight: 35,
        letterSpacing: -0.27,
        fontFeatures: _tabularFigures,
      ),
      priceMd: _text(
        family: BosonFonts.display,
        fontSize: 19,
        fontWeight: FontWeight.w500,
        lineHeight: 25,
        letterSpacing: -0.19,
        fontFeatures: _tabularFigures,
      ),
      priceSm: _text(
        family: BosonFonts.display,
        fontSize: 17,
        fontWeight: FontWeight.w500,
        lineHeight: 22,
        letterSpacing: -0.17,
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
  final TextStyle figuresMd;
  final TextStyle figuresSm;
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
    TextStyle? figuresMd,
    TextStyle? figuresSm,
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
      figuresMd: figuresMd ?? this.figuresMd,
      figuresSm: figuresSm ?? this.figuresSm,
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
      figuresMd: mix(figuresMd, other.figuresMd),
      figuresSm: mix(figuresSm, other.figuresSm),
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
