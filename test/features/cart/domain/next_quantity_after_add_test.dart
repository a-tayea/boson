import 'package:boson/features/cart/domain/next_quantity_after_add.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('nextQuantityAfterAdd', () {
    test('adds onto a missing line', () {
      expect(nextQuantityAfterAdd(displayedQuantity: 0, addQuantity: 1), 1);
    });

    test('adds below the cap', () {
      expect(nextQuantityAfterAdd(displayedQuantity: 7, addQuantity: 2), 9);
    });

    test('reaches the cap exactly', () {
      expect(nextQuantityAfterAdd(displayedQuantity: 9, addQuantity: 1), 10);
    });

    test('caps an add that would pass 10', () {
      expect(nextQuantityAfterAdd(displayedQuantity: 8, addQuantity: 5), 10);
    });

    test('a line already at the cap sends nothing', () {
      expect(
        nextQuantityAfterAdd(displayedQuantity: 10, addQuantity: 1),
        isNull,
      );
    });

    test('a line above the cap is set back to 10', () {
      expect(nextQuantityAfterAdd(displayedQuantity: 11, addQuantity: 1), 10);
    });

    test('a negative displayed quantity is a programming error', () {
      expect(
        () => nextQuantityAfterAdd(displayedQuantity: -1, addQuantity: 1),
        throwsArgumentError,
      );
    });

    test('a non-positive add is a programming error', () {
      expect(
        () => nextQuantityAfterAdd(displayedQuantity: 1, addQuantity: 0),
        throwsArgumentError,
      );
    });
  });
}
