import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/orders/domain/use_cases/order_use_cases.dart';
import 'package:boson/features/orders/presentation/order_confirmation_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Loads one order for `/order-confirmation/:id`.
///
/// The route creates and closes this cubit. It does not share the checkout
/// session. A second [load] while one is running returns immediately.
final class OrderConfirmationCubit extends Cubit<OrderConfirmationState> {
  /// Starts in [OrderConfirmationLoading] and loads [orderId] immediately.
  OrderConfirmationCubit(this._getOrderDetails, {required this.orderId})
    : super(const OrderConfirmationLoading()) {
    unawaited(load());
  }

  final GetOrderDetails _getOrderDetails;

  /// Id from the route. A non-uuid is not found.
  final String orderId;

  var _inFlight = false;

  /// Loads again after a failure.
  Future<void> retry() => load();

  /// Loads [orderId]. A call that arrives while one is running returns.
  Future<void> load() async {
    if (_inFlight) {
      return;
    }
    _inFlight = true;
    try {
      if (state is! OrderConfirmationLoading) {
        if (isClosed) {
          return;
        }
        emit(const OrderConfirmationLoading());
      }
      final result = await _getOrderDetails(orderId);
      if (isClosed) {
        return;
      }
      switch (result) {
        case Ok(:final value):
          emit(OrderConfirmationLoaded(value));
        case Err(failure: NotFoundFailure()):
          emit(const OrderConfirmationNotFound());
        case Err(:final failure):
          emit(OrderConfirmationFailure(failure));
      }
    } finally {
      _inFlight = false;
    }
  }
}
