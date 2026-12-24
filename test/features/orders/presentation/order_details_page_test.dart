import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:boson/features/orders/domain/entities/order_item.dart';
import 'package:boson/features/orders/domain/repositories/order_repository.dart';
import 'package:boson/features/orders/domain/use_cases/order_use_cases.dart';
import 'package:boson/features/orders/presentation/bloc/order_bloc.dart';
import 'package:boson/features/orders/presentation/pages/order_details_page.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class _MockOrderRepository extends Mock implements OrderRepository {}

const _orderId = 'a6000000-0000-4000-8000-000000000001';

void main() {
  late _MockOrderRepository repository;
  OrderBloc? bloc;

  setUp(() {
    repository = _MockOrderRepository();
    bloc = null;
  });

  tearDown(() {
    final current = bloc;
    if (current != null && !current.isClosed) {
      // Awaited close can stall after droppable cancel work in a widget test.
      unawaited(current.close());
    }
  });

  Future<void> pumpDetails(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // setUp runs outside the test's fake clock. A bloc created there never
    // finishes its load during pump(), so this one is created in the test.
    final orderBloc = OrderBloc(
      getCartTotal: GetCartTotal(repository),
      placeOrder: PlaceOrder(repository),
      getOrders: GetOrders(repository),
      getOrderDetails: GetOrderDetails(repository),
      cancelOrder: CancelOrder(repository),
      createIdempotencyKey: () => 'a6400000-0000-4000-8000-000000000001',
    );
    bloc = orderBloc;
    final router = GoRouter(
      initialLocation: '/orders/$_orderId',
      routes: [
        GoRoute(
          path: '/orders/:id',
          builder: (context, state) => OrderDetailsPage(orderId: _orderId),
        ),
        GoRoute(
          path: '/orders',
          builder: (context, state) => const Text('Orders'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      RepositoryProvider<CatalogImageUrls>.value(
        value: const CatalogImageUrls('https://example.test'),
        child: BlocProvider<OrderBloc>.value(
          value: orderBloc,
          child: MaterialApp.router(
            theme: bosonTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump();
    }
  }

  testWidgets('cancel failure keeps the message and Retry reopens confirm', (
    tester,
  ) async {
    when(() => repository.getOrderDetails(_orderId))
        .thenAnswer((_) async => Ok(_order()));
    when(() => repository.cancelOrder(_orderId))
        .thenAnswer((_) async => const Err(NetworkFailure()));

    await pumpDetails(tester);

    expect(find.text('Cancel order'), findsOneWidget);
    await tester.tap(find.text('Cancel order'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel order'));
    for (var i = 0; i < 8; i++) {
      await tester.pump();
    }

    expect(find.text('Could not cancel this order.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Keep order'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Cancel order'), findsOneWidget);
  });

  testWidgets('cannot-cancel hides Retry after the order is confirmed', (
    tester,
  ) async {
    when(() => repository.getOrderDetails(_orderId))
        .thenAnswer((_) async => Ok(_order()));
    when(() => repository.cancelOrder(_orderId))
        .thenAnswer((_) async => const Err(ValidationFailure()));

    await pumpDetails(tester);

    expect(find.text('Cancel order'), findsOneWidget);
    await tester.tap(find.text('Cancel order'));
    await tester.pump();
    when(() => repository.getOrderDetails(_orderId))
        .thenAnswer((_) async => Ok(_order(status: 'confirmed')));
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel order'));
    for (var i = 0; i < 8; i++) {
      await tester.pump();
    }

    expect(find.text('This order can no longer be cancelled.'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Cancel order'), findsNothing);
  });
}

Order _order({String status = 'pending'}) {
  return Order(
    id: _orderId,
    orderNumber: 1,
    status: status,
    paymentMethod: 'cod',
    paymentStatus: 'pending',
    shippingFeePiasters: 5000,
    subtotalPiasters: 40000,
    totalPiasters: 45000,
    addressLine: '12 Nile St',
    city: 'Cairo',
    area: 'Zamalek',
    phoneSnapshot: '+201012345678',
    fullNameSnapshot: 'Ada Lovelace',
    createdAt: DateTime.utc(2026, 6, 17, 17),
    items: const [
      OrderItem(
        id: 'a6100000-0000-4000-8000-000000000001',
        variantId: 'a3000000-0000-4000-8000-000000000001',
        quantity: 2,
        unitPricePiasters: 20000,
        nameSnapshot: 'Order phone',
        colorSnapshot: 'Black',
        sizeSnapshot: '128 GB',
        imageSnapshot: 'orders/a.png',
      ),
    ],
  );
}
