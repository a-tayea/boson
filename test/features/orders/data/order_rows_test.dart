import 'package:boson/features/orders/data/models/order_rows.dart';
import 'package:flutter_test/flutter_test.dart';

const _orderId = 'a6000000-0000-4000-8000-000000000001';
const _itemId = 'a6100000-0000-4000-8000-000000000001';
const _variantId = 'a3000000-0000-4000-8000-000000000001';

void main() {
  group('parseCartTotal', () {
    test('reads a totals row', () {
      final total = parseCartTotal({
        'subtotal': 40000,
        'shipping': 5000,
        'total': 45000,
      });

      expect(total.subtotal, 40000);
      expect(total.shipping, 5000);
      expect(total.total, 45000);
    });

    test('reads empty-cart zeros', () {
      final total = parseCartTotal({'subtotal': 0, 'shipping': 0, 'total': 0});

      expect(total.subtotal, 0);
      expect(total.shipping, 0);
      expect(total.total, 0);
    });

    test('rejects a total that is not an int', () {
      expect(
        () => parseCartTotal({
          'subtotal': 40000,
          'shipping': 5000,
          'total': 45000.0,
        }),
        _column('total'),
      );
    });

    test('rejects a mismatched total', () {
      expect(
        () => parseCartTotal({'subtotal': 40000, 'shipping': 5000, 'total': 1}),
        _column('total'),
      );
    });
  });

  group('parseOrder', () {
    test('reads an order with snapshots', () {
      final order = parseOrder(_orderRow());

      expect(order.id, _orderId);
      expect(order.orderNumber, 1);
      expect(order.status, 'pending');
      expect(order.paymentMethod, 'cod');
      expect(order.paymentStatus, 'pending');
      expect(order.subtotalPiasters, 40000);
      expect(order.shippingFeePiasters, 5000);
      expect(order.totalPiasters, 45000);
      expect(order.addressLine, '12 Nile St');
      expect(order.city, 'Cairo');
      expect(order.area, 'Zamalek');
      expect(order.phoneSnapshot, '+201012345678');
      expect(order.fullNameSnapshot, 'Ada Lovelace');
      expect(order.createdAt, DateTime.utc(2026, 6, 17, 17));
      expect(order.createdAt.isUtc, isTrue);
      expect(order.items, hasLength(1));
      expect(order.items.single.nameSnapshot, 'Order phone');
      expect(order.items.single.colorSnapshot, 'Black');
      expect(order.items.single.sizeSnapshot, '128 GB');
      expect(order.items.single.imageSnapshot, 'orders/a.png');
    });

    test('reads null optional snapshots, name, and area', () {
      final order = parseOrder(
        _orderRow(
          area: null,
          fullName: null,
          color: null,
          size: null,
          image: null,
        ),
      );

      expect(order.area, isNull);
      expect(order.fullNameSnapshot, isNull);
      expect(order.items.single.colorSnapshot, isNull);
      expect(order.items.single.sizeSnapshot, isNull);
      expect(order.items.single.imageSnapshot, isNull);
    });

    test('converts an explicit offset to UTC', () {
      final order = parseOrder(
        _orderRow(createdAt: '2026-06-17T19:00:00+02:00'),
      );

      expect(order.createdAt, DateTime.utc(2026, 6, 17, 17));
      expect(order.createdAt.isUtc, isTrue);
    });

    test('rejects a timestamp without a timezone', () {
      expect(
        () => parseOrder(_orderRow(createdAt: '2026-06-17T17:00:00')),
        _column('created_at'),
      );
    });

    test('rejects a bad order id', () {
      expect(() => parseOrder(_orderRow(id: 'not-a-uuid')), _column('id'));
    });

    test('rejects an unknown status', () {
      expect(
        () => parseOrder(_orderRow(status: 'refunded')),
        _column('status'),
      );
    });

    test('rejects a mismatched stored total', () {
      expect(() => parseOrder(_orderRow(total: 1)), _column('total_piasters'));
    });

    test('rejects a blank address line', () {
      expect(() => parseOrder(_orderRow(line: '  ')), _column('line'));
    });

    test('rejects a missing city', () {
      expect(() => parseOrder(_orderRow(city: null)), _column('city'));
    });

    test('rejects a blank image snapshot', () {
      expect(() => parseOrder(_orderRow(image: '')), _column('image_snapshot'));
    });

    test('rejects an absolute image snapshot', () {
      expect(
        () => parseOrder(_orderRow(image: 'https://cdn.example/a.png')),
        _column('image_snapshot'),
      );
    });

    test('rejects a non-positive item quantity', () {
      expect(() => parseOrder(_orderRow(quantity: 0)), _column('quantity'));
    });
  });
}

Matcher _column(String name) {
  return throwsA(
    isA<FormatException>().having((error) => error.message, 'message', name),
  );
}

Map<String, dynamic> _orderRow({
  String id = _orderId,
  String createdAt = '2026-06-17T17:00:00Z',
  String status = 'pending',
  Object? total = 45000,
  Object? line = '12 Nile St',
  Object? city = 'Cairo',
  Object? area = 'Zamalek',
  Object? fullName = 'Ada Lovelace',
  Object? quantity = 2,
  Object? color = 'Black',
  Object? size = '128 GB',
  Object? image = 'orders/a.png',
}) {
  return {
    'id': id,
    'order_number': 1,
    'status': status,
    'payment_method': 'cod',
    'payment_status': 'pending',
    'shipping_fee_piasters': 5000,
    'subtotal_piasters': 40000,
    'total_piasters': total,
    'address_snapshot': {'line': line, 'city': city, 'area': area},
    'phone_snapshot': '+201012345678',
    'full_name_snapshot': fullName,
    'created_at': createdAt,
    'order_items': [
      {
        'id': _itemId,
        'variant_id': _variantId,
        'quantity': quantity,
        'unit_price_piasters': 20000,
        'name_snapshot': 'Order phone',
        'color_snapshot': color,
        'size_snapshot': size,
        'image_snapshot': image,
      },
    ],
  };
}
