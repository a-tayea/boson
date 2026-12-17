import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/entities/product_variant.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/product_details_cubit.dart';
import 'package:boson/features/catalog/presentation/product_details_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCatalogRepository extends Mock implements CatalogRepository {}

const _phonesId = 'a1000000-0000-4000-8000-000000000001';
const _productId = 'a2000000-0000-4000-8000-000000000001';

void main() {
  late _MockCatalogRepository repository;
  ProductDetailsCubit? cubit;

  setUp(() {
    repository = _MockCatalogRepository();
  });

  tearDown(() async {
    final current = cubit;
    if (current != null && !current.isClosed) {
      await current.close();
    }
    cubit = null;
  });

  ProductDetailsCubit openCubit() {
    final created = ProductDetailsCubit(
      GetProductDetails(repository),
      productId: _productId,
    );
    cubit = created;
    return created;
  }

  Future<void> expectNoEmission(
    ProductDetailsCubit details,
    void Function() select,
  ) async {
    final emitted = <ProductDetailsState>[];
    final subscription = details.stream.listen(emitted.add);
    select();
    await pumpEventQueue();
    await subscription.cancel();
    expect(emitted, isEmpty);
  }

  test('a found product ends loaded', () async {
    final product = _product();
    when(() => repository.getProductDetails(_productId))
        .thenAnswer((_) async => Ok(product));

    final details = openCubit();

    await expectLater(details.stream, emits(ProductDetailsLoaded(product)));
  });

  test('a missing product ends not found', () async {
    when(() => repository.getProductDetails(_productId))
        .thenAnswer((_) async => const Err(NotFoundFailure()));

    final details = openCubit();

    await expectLater(details.stream, emits(const ProductDetailsNotFound()));
  });

  test('a network failure stays a failure', () async {
    when(() => repository.getProductDetails(_productId))
        .thenAnswer((_) async => const Err(NetworkFailure()));

    final details = openCubit();

    await expectLater(
      details.stream,
      emits(const ProductDetailsFailure(NetworkFailure())),
    );
  });

  test('retry from a failure emits loading then loaded', () async {
    final product = _product();
    when(() => repository.getProductDetails(_productId))
        .thenAnswer((_) async => const Err(NetworkFailure()));
    final details = openCubit();
    await expectLater(
      details.stream,
      emits(const ProductDetailsFailure(NetworkFailure())),
    );

    when(() => repository.getProductDetails(_productId))
        .thenAnswer((_) async => Ok(product));
    final states = expectLater(
      details.stream,
      emitsInOrder([
        const ProductDetailsLoading(),
        ProductDetailsLoaded(product),
      ]),
    );
    await details.retry();
    await states;
  });

  test('closing during the load does not throw', () async {
    final gate = Completer<Result<Product>>();
    when(() => repository.getProductDetails(_productId))
        .thenAnswer((_) => gate.future);
    final details = openCubit();

    await details.close();
    gate.complete(Ok(_product()));
    await pumpEventQueue();

    expect(details.isClosed, isTrue);
    expect(details.state, const ProductDetailsLoading());
  });

  test('a thrown load still allows retry', () async {
    when(() => repository.getProductDetails(_productId)).thenAnswer((_) async {
      throw StateError('bad row');
    });

    Object? thrown;
    await runZonedGuarded(
      () async {
        openCubit();
        await pumpEventQueue();
      },
      (error, _) {
        thrown = error;
      },
    );

    expect(thrown, isA<StateError>());
    expect(cubit!.state, const ProductDetailsLoading());

    final product = _product();
    when(() => repository.getProductDetails(_productId))
        .thenAnswer((_) async => Ok(product));
    await cubit!.retry();

    expect(cubit!.state, ProductDetailsLoaded(product));
    verify(() => repository.getProductDetails(_productId)).called(2);
  });

  test('a second load while one is running does not start another', () async {
    final gates = <Completer<Result<Product>>>[];
    when(() => repository.getProductDetails(_productId)).thenAnswer((_) {
      final gate = Completer<Result<Product>>();
      gates.add(gate);
      return gate.future;
    });
    final details = openCubit();
    final product = _product();

    await details.load();
    unawaited(details.load());
    await Future<void>.delayed(Duration.zero);

    expect(gates, hasLength(1));
    gates.single.complete(Ok(product));
    await expectLater(details.stream, emits(ProductDetailsLoaded(product)));
  });

  test('the cheaper in-stock pair is selected, selectColor moves the size, '
      'and a disabled option emits nothing', () async {
    final midnight = _variant(
      id: 'a',
      color: 'Midnight',
      storageOrSize: '8 kg',
      pricePiasters: 50,
      stock: 0,
    );
    final white = _variant(
      id: 'b',
      color: 'White',
      storageOrSize: '8 kg',
      pricePiasters: 100,
      stock: 8,
    );
    final silver = _variant(
      id: 'c',
      color: 'Silver',
      storageOrSize: '7 kg',
      pricePiasters: 150,
      stock: 7,
    );
    final silverLater = _variant(
      id: 'd',
      color: 'Silver',
      storageOrSize: '9 kg',
      pricePiasters: 180,
      stock: 4,
    );
    final product = _product(variants: [silverLater, silver, white, midnight]);
    when(() => repository.getProductDetails(_productId))
        .thenAnswer((_) async => Ok(product));

    final details = openCubit();

    await expectLater(
      details.stream,
      emits(
        ProductDetailsLoaded(
          product,
          selectedColor: 'White',
          selectedStorageOrSize: '8 kg',
        ),
      ),
    );
    final opened = details.state as ProductDetailsLoaded;
    expect(opened.selection.variant, white);
    expect(opened.selection.color, opened.selectedColor);
    expect(opened.selection.storageOrSize, opened.selectedStorageOrSize);

    final moved = expectLater(
      details.stream,
      emits(
        ProductDetailsLoaded(
          product,
          selectedColor: 'Silver',
          selectedStorageOrSize: '7 kg',
        ),
      ),
    );
    details.selectColor('Silver');
    await moved;
    final selected = details.state as ProductDetailsLoaded;
    expect(selected.selection.variant, silver);
    expect(selected.selection.color, selected.selectedColor);
    expect(selected.selection.storageOrSize, selected.selectedStorageOrSize);

    await expectNoEmission(details, () => details.selectColor('Midnight'));

    final laterSize = expectLater(
      details.stream,
      emits(
        ProductDetailsLoaded(
          product,
          selectedColor: 'Silver',
          selectedStorageOrSize: '9 kg',
        ),
      ),
    );
    details.selectSize('9 kg');
    await laterSize;

    await expectNoEmission(details, () => details.selectSize('8 kg'));
  });
}

Product _product({List<ProductVariant> variants = const []}) {
  return Product(
    id: _productId,
    categoryId: _phonesId,
    name: 'Galaxy S24 Ultra 5G',
    description: 'Titanium flagship.',
    specs: null,
    rating: const ProductRating(average: null, count: 0),
    createdAt: DateTime.utc(2026, 6, 17, 17),
    variants: variants,
  );
}

ProductVariant _variant({
  required String id,
  required String color,
  required String storageOrSize,
  required int pricePiasters,
  required int stock,
}) {
  return ProductVariant(
    id: id,
    productId: _productId,
    color: color,
    storageOrSize: storageOrSize,
    pricePiasters: pricePiasters,
    stock: stock,
    thumbnailPath: null,
    imagePaths: const [],
  );
}
