import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:boson/features/orders/domain/repositories/order_repository.dart';
import 'package:boson/features/orders/domain/use_cases/order_use_cases.dart';
import 'package:boson/features/orders/presentation/order_confirmation_cubit.dart';
import 'package:boson/features/orders/presentation/order_confirmation_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockOrderRepository extends Mock implements OrderRepository {}

const _orderId = 'a6000000-0000-4000-8000-000000000001';

void main() {
  late _MockOrderRepository repository;
  OrderConfirmationCubit? cubit;

  setUp(() {
    repository = _MockOrderRepository();
  });

  tearDown(() async {
    final current = cubit;
    if (current != null && !current.isClosed) {
      await current.close();
    }
    cubit = null;
  });

  OrderConfirmationCubit openCubit() {
    final created = OrderConfirmationCubit(
      GetOrderDetails(repository),
      orderId: _orderId,
    );
    cubit = created;
    return created;
  }

  test('a found order ends loaded', () async {
    final order = _order();
    when(() => repository.getOrderDetails(_orderId))
        .thenAnswer((_) async => Ok(order));

    final details = openCubit();

    await expectLater(details.stream, emits(OrderConfirmationLoaded(order)));
  });

  test('a missing order ends not found', () async {
    when(() => repository.getOrderDetails(_orderId))
        .thenAnswer((_) async => const Err(NotFoundFailure()));

    final details = openCubit();

    await expectLater(details.stream, emits(const OrderConfirmationNotFound()));
  });

  test('a network failure can be retried', () async {
    final order = _order();
    var calls = 0;
    when(() => repository.getOrderDetails(_orderId)).thenAnswer((_) async {
      calls++;
      if (calls == 1) {
        return const Err(NetworkFailure());
      }
      return Ok(order);
    });

    final details = openCubit();
    await expectLater(
      details.stream,
      emits(const OrderConfirmationFailure(NetworkFailure())),
    );

    await details.retry();

    expect(details.state, OrderConfirmationLoaded(order));
    expect(calls, 2);
  });
}

Order _order() {
  return Order(
    id: _orderId,
    orderNumber: 7,
    status: 'pending',
    paymentMethod: 'cod',
    paymentStatus: 'pending',
    shippingFeePiasters: 5000,
    subtotalPiasters: 40000,
    totalPiasters: 45000,
    addressLine: '14 El Tahrir',
    city: 'Giza',
    area: null,
    phoneSnapshot: '+201012345678',
    fullNameSnapshot: null,
    createdAt: DateTime.utc(2026),
    items: const [],
  );
}
