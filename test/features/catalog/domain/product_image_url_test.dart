import 'package:boson/features/catalog/domain/product_image_url.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const path = 'phones/nokia-g22/blue/1.png';
  const url =
      'http://10.0.2.2:54321/storage/v1/object/public/product-images/'
      'phones/nokia-g22/blue/1.png';

  group('buildProductImageUrl', () {
    test('joins the project URL and a relative key', () {
      expect(
        buildProductImageUrl(supabaseUrl: 'http://10.0.2.2:54321', path: path),
        url,
      );
    });

    test('strips one trailing slash on the project URL', () {
      expect(
        buildProductImageUrl(supabaseUrl: 'http://10.0.2.2:54321/', path: path),
        url,
      );
    });

    test('rejects an empty path', () {
      expect(
        () => buildProductImageUrl(
          supabaseUrl: 'http://10.0.2.2:54321',
          path: '   ',
        ),
        throwsArgumentError,
      );
    });

    test('rejects an empty project URL', () {
      expect(
        () => buildProductImageUrl(supabaseUrl: ' ', path: path),
        throwsArgumentError,
      );
    });

    test('rejects a leading slash', () {
      expect(
        () => buildProductImageUrl(
          supabaseUrl: 'http://10.0.2.2:54321',
          path: '/phones/nokia-g22/blue/1.png',
        ),
        throwsArgumentError,
      );
    });

    test('rejects an absolute path', () {
      expect(
        () => buildProductImageUrl(
          supabaseUrl: 'http://10.0.2.2:54321',
          path: 'https://cdn.example/phones/nokia-g22/blue/1.png',
        ),
        throwsArgumentError,
      );
    });
  });
}
