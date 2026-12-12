import 'package:boson/features/catalog/presentation/catalog_list_location.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('home and a category slug are list locations', () {
    expect(catalogListLocation('/'), '/');
    expect(catalogListLocation('/category/phones'), '/category/phones');
  });

  test('a product path is not a list location', () {
    expect(catalogListLocation('/product/abc'), isNull);
    expect(catalogListLocation('/search'), isNull);
    expect(catalogListLocation('/category'), isNull);
    expect(catalogListLocation('/category/phones/extra'), isNull);
  });
}
