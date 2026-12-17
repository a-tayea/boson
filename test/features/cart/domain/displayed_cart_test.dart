import 'package:boson/features/cart/domain/displayed_cart.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/entities/cart_line_seed.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = 'a3000000-0000-4000-8000-000000000001';
const _b = 'a3000000-0000-4000-8000-000000000002';

const _seed = CartLineSeed(
  productId: 'a2000000-0000-4000-8000-000000000001',
  unitPricePiasters: 1000,
  name: 'Phone',
  color: 'Gray',
  storageOrSize: '128 GB',
  thumbnailPath: 'phones/1.png',
  stock: 2,
);

void main() {
  group('enqueueCartAction', () {
    test('collapses pending sets and keeps the earlier position', () {
      final pending = [
        const QueuedSet(variantId: _a, quantity: 2),
        const QueuedSet(variantId: _b, quantity: 1),
        const QueuedSet(variantId: _a, quantity: 3),
      ];

      final result = enqueueCartAction(
        pending: pending,
        inFlight: const QueuedSet(variantId: _a, quantity: 1),
        variantInConfirmed: true,
        action: const QueuedSet(variantId: _a, quantity: 9),
      );

      expect(result, const [
        QueuedSet(variantId: _a, quantity: 9),
        QueuedSet(variantId: _b, quantity: 1),
      ]);
      expect(pending, hasLength(3));
    });

    test('does not rewrite the in-flight set', () {
      const inFlight = QueuedSet(variantId: _a, quantity: 2);

      enqueueCartAction(
        pending: const [QueuedSet(variantId: _a, quantity: 3)],
        inFlight: inFlight,
        variantInConfirmed: true,
        action: const QueuedSet(variantId: _a, quantity: 8),
      );

      expect(inFlight.quantity, 2);
    });

    test('keeps a stored seed when the new set has none', () {
      final result = enqueueCartAction(
        pending: const [QueuedSet(variantId: _a, quantity: 2, seed: _seed)],
        inFlight: null,
        variantInConfirmed: false,
        action: const QueuedSet(variantId: _a, quantity: 4),
      );

      expect(result, const [
        QueuedSet(variantId: _a, quantity: 4, seed: _seed),
      ]);
    });

    test('a set after a remove stays behind that remove', () {
      final result = enqueueCartAction(
        pending: const [
          QueuedSet(variantId: _a, quantity: 2, seed: _seed),
          QueuedRemove(_a),
        ],
        inFlight: null,
        variantInConfirmed: true,
        action: const QueuedSet(variantId: _a, quantity: 4, seed: _seed),
      );

      expect(result, const [
        QueuedSet(variantId: _a, quantity: 2, seed: _seed),
        QueuedRemove(_a),
        QueuedSet(variantId: _a, quantity: 4, seed: _seed),
      ]);
    });

    test('a later set collapses only the group after the remove', () {
      final result = enqueueCartAction(
        pending: const [
          QueuedRemove(_a),
          QueuedSet(variantId: _a, quantity: 1, seed: _seed),
          QueuedSet(variantId: _b, quantity: 1),
        ],
        inFlight: null,
        variantInConfirmed: true,
        action: const QueuedSet(variantId: _a, quantity: 4),
      );

      expect(result, const [
        QueuedRemove(_a),
        QueuedSet(variantId: _a, quantity: 4, seed: _seed),
        QueuedSet(variantId: _b, quantity: 1),
      ]);
    });

    test('a remove drops pending sets and keeps other variants', () {
      final result = enqueueCartAction(
        pending: const [
          QueuedSet(variantId: _a, quantity: 5),
          QueuedSet(variantId: _b, quantity: 1),
        ],
        inFlight: null,
        variantInConfirmed: true,
        action: const QueuedRemove(_a),
      );

      expect(result, const [
        QueuedSet(variantId: _b, quantity: 1),
        QueuedRemove(_a),
      ]);
    });

    test('a second remove does not add another', () {
      final result = enqueueCartAction(
        pending: const [
          QueuedRemove(_a),
          QueuedSet(variantId: _a, quantity: 1),
        ],
        inFlight: null,
        variantInConfirmed: true,
        action: const QueuedRemove(_a),
      );

      expect(result, const [QueuedRemove(_a)]);
    });

    test('a remove cancels an unsent add', () {
      final result = enqueueCartAction(
        pending: const [QueuedSet(variantId: _a, quantity: 1, seed: _seed)],
        inFlight: null,
        variantInConfirmed: false,
        action: const QueuedRemove(_a),
      );

      expect(result, isEmpty);
    });

    test('a remove stays queued behind an in-flight set', () {
      final result = enqueueCartAction(
        pending: const [QueuedSet(variantId: _a, quantity: 5, seed: _seed)],
        inFlight: const QueuedSet(variantId: _a, quantity: 1, seed: _seed),
        variantInConfirmed: false,
        action: const QueuedRemove(_a),
      );

      expect(result, const [QueuedRemove(_a)]);
    });
  });

  group('projectDisplayedCart', () {
    test('changes quantity and isShort on an existing line', () {
      final confirmed = [_line(quantity: 1, stock: 2)];

      final displayed = projectDisplayedCart(
        confirmed: confirmed,
        actions: const [QueuedSet(variantId: _a, quantity: 5)],
      );

      expect(displayed, [_line(quantity: 5, stock: 2, isShort: true)]);
      expect(confirmed.single.quantity, 1);
    });

    test('appends a seeded line when the snapshot lacks the variant', () {
      final displayed = projectDisplayedCart(
        confirmed: [_line()],
        actions: const [QueuedSet(variantId: _b, quantity: 2, seed: _seed)],
      );

      expect(displayed, [
        _line(),
        _line(
          id: '',
          variantId: _b,
          quantity: 2,
          createdAt: DateTime.utc(0),
          isShort: false,
        ),
      ]);
    });

    test('a confirmed line wins over the seed', () {
      final displayed = projectDisplayedCart(
        confirmed: [_line(unitPricePiasters: 2500)],
        actions: const [QueuedSet(variantId: _a, quantity: 3, seed: _seed)],
      );

      expect(displayed, [
        _line(quantity: 3, unitPricePiasters: 2500, isShort: true),
      ]);
    });

    test('a remove drops the variant and keeps order', () {
      final displayed = projectDisplayedCart(
        confirmed: [
          _line(),
          _line(variantId: _b, id: _bLine),
        ],
        actions: const [QueuedRemove(_a)],
      );

      expect(displayed, [_line(variantId: _b, id: _bLine)]);
    });

    test('a set for a missing line without a seed is a programming error', () {
      expect(
        () => projectDisplayedCart(
          confirmed: const [],
          actions: const [QueuedSet(variantId: _a, quantity: 1)],
        ),
        throwsArgumentError,
      );
    });
  });
}

const _bLine = 'a4000000-0000-4000-8000-000000000002';

CartLine _line({
  String id = 'a4000000-0000-4000-8000-000000000001',
  String variantId = _a,
  int quantity = 1,
  int unitPricePiasters = 1000,
  int stock = 2,
  bool? isShort,
  DateTime? createdAt,
}) {
  return CartLine(
    id: id,
    createdAt: createdAt ?? DateTime.utc(2026, 6, 17),
    variantId: variantId,
    productId: _seed.productId,
    quantity: quantity,
    unitPricePiasters: unitPricePiasters,
    name: _seed.name,
    color: _seed.color,
    storageOrSize: _seed.storageOrSize,
    thumbnailPath: _seed.thumbnailPath,
    stock: stock,
    isAvailable: true,
    isShort: isShort ?? stock < quantity,
  );
}
