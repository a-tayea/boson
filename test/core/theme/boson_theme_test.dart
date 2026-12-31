import 'package:boson/core/theme/boson_colors.dart';
import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_status_colors.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('bosonTheme', () {
    test('uses white pages', () {
      expect(bosonTheme.useMaterial3, isTrue);
      expect(bosonTheme.brightness, Brightness.light);
      expect(bosonTheme.scaffoldBackgroundColor, BosonColors.surface);
      expect(bosonTheme.colorScheme.surface, BosonColors.surface);
      expect(bosonTheme.colorScheme.primary, BosonColors.primary);
      expect(bosonTheme.colorScheme.secondary, BosonColors.secondary);
      expect(bosonTheme.colorScheme.surfaceTint, Colors.transparent);
      expect(bosonTheme.materialTapTargetSize, MaterialTapTargetSize.padded);
    });

    test('maps headings, body, and tabular prices', () {
      final type = bosonTheme.extension<BosonTypeScale>();

      expect(type, isNotNull);
      expect(
        bosonTheme.textTheme.headlineMedium?.fontFamily,
        BosonFonts.display,
      );
      expect(bosonTheme.textTheme.bodyMedium?.fontFamily, BosonFonts.body);
      expect(type!.priceMd.fontFamily, BosonFonts.display);
      expect(
        type.priceMd.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(
        type.figuresSm.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
    });

    test('uses 14 dp buttons and inputs, and 20 dp cards', () {
      final buttonShape = bosonTheme.filledButtonTheme.style?.shape?.resolve(
        const <WidgetState>{},
      );
      final input = bosonTheme.inputDecorationTheme.enabledBorder;
      final card = bosonTheme.cardTheme.shape;

      expect(buttonShape, isA<RoundedRectangleBorder>());
      expect(
        (buttonShape! as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(BosonRadii.control),
      );
      expect(input, isA<OutlineInputBorder>());
      expect(
        (input! as OutlineInputBorder).borderRadius,
        BorderRadius.circular(BosonRadii.control),
      );
      expect(card, isA<RoundedRectangleBorder>());
      expect(
        (card! as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(BosonRadii.stage),
      );
    });
  });

  group('BosonStatusColors', () {
    final colors = BosonStatusColors.light();

    test('copyWith replaces only the given color', () {
      final copied = colors.copyWith(success: const Color(0xFF000000));

      expect(copied.success, const Color(0xFF000000));
      expect(copied.warning, colors.warning);
    });

    test('lerp reaches the other success color', () {
      final other = colors.copyWith(success: const Color(0xFFFFFFFF));

      expect(colors.lerp(other, 0).success, colors.success);
      expect(colors.lerp(other, 1).success, const Color(0xFFFFFFFF));
    });
  });
}
