import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:boson/features/orders/domain/entities/order_item.dart';
import 'package:intl/intl.dart';

/// Local calendar date for an order timestamp stored in UTC.
String formatOrderDate(DateTime createdAt) {
  return DateFormat.yMMMd('en').format(createdAt.toLocal());
}

/// Units across every snapshot line.
int orderUnitCount(Order order) {
  var count = 0;
  for (final item in order.items) {
    count += item.quantity;
  }
  return count;
}

/// First three snapshot lines for the history thumbnail strip.
List<OrderItem> orderPreviewItems(Order order) {
  if (order.items.length <= 3) {
    return order.items;
  }
  return order.items.sublist(0, 3);
}

/// Lines beyond the three-thumbnail preview. Zero when every line is shown.
int orderPreviewOverflow(Order order) {
  final extra = order.items.length - 3;
  return extra < 0 ? 0 : extra;
}

/// Forward progress index. Cancelled orders have no stepper.
int? orderProgressIndex(String status) {
  return switch (status) {
    'pending' => 0,
    'confirmed' => 1,
    'shipped' => 2,
    'delivered' => 3,
    _ => null,
  };
}
