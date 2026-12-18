import 'package:boson/features/orders/domain/entities/order_item.dart';

/// One order loaded by uuid.
///
/// Contact and line fields are snapshots taken at placement. [orderNumber]
/// is the unpadded identity value. The `BOS-` label is display-only and is
/// not stored. This entity does not carry `idempotency_key` or `user_id`.
final class Order {
  /// Creates an order. [createdAt] is the placement time, in UTC.
  const Order({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.shippingFeePiasters,
    required this.subtotalPiasters,
    required this.totalPiasters,
    required this.addressLine,
    required this.city,
    required this.area,
    required this.phoneSnapshot,
    required this.fullNameSnapshot,
    required this.createdAt,
    required this.items,
  });

  /// Order uuid. Routes and details use this, not [orderNumber].
  final String id;

  /// Identity value used to build the customer-facing label.
  final int orderNumber;

  /// `pending`, `confirmed`, `shipped`, `delivered`, or `cancelled`.
  final String status;

  /// Payment method. V1 stores `cod`.
  final String paymentMethod;

  /// `pending`, `paid`, or `failed`.
  final String paymentStatus;

  /// Shipping fee in piasters at placement.
  final int shippingFeePiasters;

  /// Line sum in piasters at placement. Greater than zero.
  final int subtotalPiasters;

  /// Payable amount in piasters. Equals subtotal plus shipping.
  final int totalPiasters;

  /// Address line from `address_snapshot.line`.
  final String addressLine;

  /// City from `address_snapshot.city`.
  final String city;

  /// Area from `address_snapshot.area`, or null when none was stored.
  final String? area;

  /// Delivery phone at placement.
  final String phoneSnapshot;

  /// Optional recipient name at placement.
  final String? fullNameSnapshot;

  /// Placement time, in UTC.
  final DateTime createdAt;

  /// Snapshot lines, ordered by item id.
  final List<OrderItem> items;

  @override
  bool operator ==(Object other) {
    return other is Order &&
        other.id == id &&
        other.orderNumber == orderNumber &&
        other.status == status &&
        other.paymentMethod == paymentMethod &&
        other.paymentStatus == paymentStatus &&
        other.shippingFeePiasters == shippingFeePiasters &&
        other.subtotalPiasters == subtotalPiasters &&
        other.totalPiasters == totalPiasters &&
        other.addressLine == addressLine &&
        other.city == city &&
        other.area == area &&
        other.phoneSnapshot == phoneSnapshot &&
        other.fullNameSnapshot == fullNameSnapshot &&
        other.createdAt == createdAt &&
        _itemsEqual(other.items, items);
  }

  @override
  int get hashCode => Object.hash(
    id,
    orderNumber,
    status,
    paymentMethod,
    paymentStatus,
    shippingFeePiasters,
    subtotalPiasters,
    totalPiasters,
    addressLine,
    city,
    area,
    phoneSnapshot,
    fullNameSnapshot,
    createdAt,
    Object.hashAll(items),
  );
}

bool _itemsEqual(List<OrderItem> a, List<OrderItem> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var index = 0; index < a.length; index++) {
    if (a[index] != b[index]) {
      return false;
    }
  }
  return true;
}
