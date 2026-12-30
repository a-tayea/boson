import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/core/widgets/boson_feedback.dart';
import 'package:boson/core/widgets/boson_glyph.dart';
import 'package:boson/core/widgets/boson_orbit.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_skeleton.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final particle = find.byKey(BosonOrbit.particleKey);

  Future<void> pump(WidgetTester tester, Widget child) {
    return tester.pumpWidget(
      MaterialApp(
        theme: bosonTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets('the particle is there only while the ring is loading', (
    tester,
  ) async {
    await pump(
      tester,
      const BosonOrbit(size: 100, period: Duration(seconds: 1)),
    );
    expect(particle, findsOneWidget);

    await pump(tester, const BosonOrbit(size: 100));
    expect(particle, findsNothing);
    expect(find.byType(BosonOrbit), findsOneWidget);
  });

  testWidgets('empty and error states show the ring without the particle', (
    tester,
  ) async {
    for (final glyph in [BosonGlyphs.search, BosonGlyphs.alert]) {
      await pump(tester, BosonFeedback(glyph: glyph, title: 'Title'));
      expect(find.byType(BosonOrbit), findsOneWidget);
      expect(particle, findsNothing);
    }
  });

  testWidgets('skeletons show neither the ring nor the particle', (
    tester,
  ) async {
    for (final skeleton in const [
      CatalogListSkeleton(showsCategories: true),
      SingleChildScrollView(child: ProductDetailsSkeleton()),
    ]) {
      await pump(tester, skeleton);
      expect(find.byType(BosonOrbit), findsNothing);
      expect(particle, findsNothing);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
